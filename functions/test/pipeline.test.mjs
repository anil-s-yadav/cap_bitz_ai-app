import test from "node:test";
import assert from "node:assert/strict";
import {
  applyRefinedSpans,
  extractCloudflareTimedWords,
  isQuotaOrRateLimitError,
  parseVttToTimedWords,
  runFreeTierTranscription,
  toWhisperLanguageCode,
  translateCuesWithGeminiFlashLite,
} from "../lib/transcribe_pipeline.js";
import {
  preflightAsrGuardInStore,
  preflightTranslateGuardInStore,
  recordProviderQuotaTripInStore,
  rollbackAsrBudgetInStore,
} from "../lib/burnout_guard.js";
import {
  MAX_DAILY_REWARDED_ADS,
  PRODUCT_IDS,
  applyPlayPurchaseInStore,
  grantAdRewardInStore,
  refundTranscriptionTokensInStore,
  reserveTranscriptionTokensInStore,
  syncUserWalletInStore,
  tokensForDurationMs,
} from "../lib/wallet.js";

test("toWhisperLanguageCode maps hinglish to hi and leaves auto/english flexible", () => {
  assert.equal(toWhisperLanguageCode("hinglish"), "hi");
  assert.equal(toWhisperLanguageCode("auto"), undefined);
  assert.equal(toWhisperLanguageCode("en", false), undefined);
  assert.equal(toWhisperLanguageCode("en-US", true), "en");
  assert.equal(toWhisperLanguageCode("mr"), "mr");
  assert.equal(toWhisperLanguageCode("mo"), "ro");
});

test("extractCloudflareTimedWords distributes proportional timings across Whisper segments", () => {
  const res = extractCloudflareTimedWords(
    {
      success: true,
      result: {
        text: "Namaste dosto welcome back",
        transcription_info: { language: "hi" },
        segments: [
          { start: 0.2, end: 1.4, text: "Namaste dosto" },
          { start: 1.5, end: 2.8, text: "welcome back" },
        ],
      },
    },
    3000,
  );

  assert.equal(res.detectedLanguage, "hi");
  assert.deepEqual(
    res.words.map((w) => w.word),
    ["Namaste", "dosto", "welcome", "back"],
  );
  assert.equal(res.words[0].startMs, 200);
  assert.equal(res.words[1].endMs, 1400);
  assert.equal(res.words[2].startMs, 1500);
  assert.equal(res.words[3].endMs, 2800);
});

test("parseVttToTimedWords handles WebVTT fallback cues cleanly", () => {
  const words = parseVttToTimedWords(
    [
      "WEBVTT",
      "",
      "00:00:00.500 --> 00:00:01.700",
      "Hello creators",
    ].join("\n"),
    3000,
  );

  assert.deepEqual(
    words.map((w) => w.word),
    ["Hello", "creators"],
  );
  assert.equal(words[0].startMs, 500);
  assert.equal(words[1].endMs, 1700);
});

test("runFreeTierTranscription auto-detects Hindi audio when English subtitles are requested and translates via Flash-Lite", async () => {
  let cfBodySeen = null;
  const result = await runFreeTierTranscription(
    {
      cloudflareAccountId: "cf_acc",
      cloudflareApiToken: "cf_tok",
      geminiApiKey: "gem_key",
      audioBase64: "AAAA",
      mimeType: "audio/m4a",
      languageCode: "en",
      durationMs: 3000,
    },
    {
      cfFetcher: async (_url, init) => {
        cfBodySeen = JSON.parse(String(init.body));
        return {
          success: true,
          result: {
            text: "नमस्ते दोस्तों स्वागत है",
            segments: [{ start: 0.1, end: 2.2, text: "नमस्ते दोस्तों स्वागत है" }],
            transcription_info: { language: "hi" },
          },
        };
      },
      geminiPoster: async (_key, payload) => {
        assert.equal(payload.model, "gemini-3.5-flash-lite");
        assert.ok(String(payload.input).includes("TRANSLATE"));
        return {
          output_text: JSON.stringify({
            spans: [{ startIdx: 0, endIdx: 3, text: "Hello friends, welcome!" }],
          }),
        };
      },
    },
  );

  assert.equal(cfBodySeen.language, undefined);
  assert.equal(result.modelPipeline, "cf-whisper-large-v3-turbo+gemini-3.5-flash-lite");
  assert.equal(result.transcript, "Hello friends, welcome!");
  assert.equal(result.words[0].startMs, 100);
  assert.equal(result.words[2].endMs, 2200);
});

test("runFreeTierTranscription uses Cloudflare task=translate fallback when English is requested and Flash-Lite is unavailable", async () => {
  const tasksSeen = [];
  const result = await runFreeTierTranscription(
    {
      cloudflareAccountId: "cf_acc",
      cloudflareApiToken: "cf_tok",
      geminiApiKey: "",
      audioBase64: "AAAA",
      mimeType: "audio/m4a",
      languageCode: "en",
      durationMs: 3000,
    },
    {
      cfFetcher: async (_url, init) => {
        const body = JSON.parse(String(init.body));
        tasksSeen.push(body.task);
        if (body.task === "transcribe") {
          return {
            success: true,
            result: {
              text: "नमस्ते दोस्तों",
              segments: [{ start: 0.2, end: 1.8, text: "नमस्ते दोस्तों" }],
              transcription_info: { language: "hi" },
            },
          };
        }
        return {
          success: true,
          result: {
            text: "Hello friends",
            segments: [{ start: 0.2, end: 1.8, text: "Hello friends" }],
          },
        };
      },
    },
  );

  assert.deepEqual(tasksSeen, ["transcribe", "translate"]);
  assert.equal(result.modelPipeline, "cf-whisper-translate");
  assert.equal(result.transcript, "Hello friends");
});

test("runFreeTierTranscription batches long (>900 words) clips instead of skipping polish/translation", async () => {
  const words = Array.from({ length: 950 }, (_, idx) => ({
    start: idx * 0.2,
    end: idx * 0.2 + 0.18,
    text: `शब्‍द${idx}`,
  }));
  let flashCalls = 0;

  const result = await runFreeTierTranscription(
    {
      cloudflareAccountId: "cf_acc",
      cloudflareApiToken: "cf_tok",
      geminiApiKey: "gem_key",
      audioBase64: "AAAA",
      mimeType: "audio/m4a",
      languageCode: "en",
      durationMs: 250_000,
    },
    {
      cfFetcher: async () => ({
        success: true,
        result: {
          text: words.map((w) => w.text).join(" "),
          segments: words,
          transcription_info: { language: "hi" },
        },
      }),
      geminiPoster: async (_key, payload) => {
        flashCalls++;
        const matches = [...String(payload.input).matchAll(/(\d+):/g)];
        const lastIdx = matches.length > 0 ? Number(matches[matches.length - 1][1]) : 0;
        return {
          output_text: JSON.stringify({
            spans: [{ startIdx: 0, endIdx: lastIdx, text: `Translated batch ${flashCalls}` }],
          }),
        };
      },
    },
  );

  assert.equal(flashCalls, 3);
  assert.equal(result.modelPipeline, "cf-whisper-large-v3-turbo+gemini-3.5-flash-lite");
});

test("runFreeTierTranscription cascades seamlessly to Gemini when Cloudflare hits 429 quota", async () => {
  const result = await runFreeTierTranscription(
    {
      cloudflareAccountId: "cf_acc",
      cloudflareApiToken: "cf_tok",
      geminiApiKey: "gem_key",
      audioBase64: "AAAA",
      mimeType: "audio/m4a",
      languageCode: "hi",
      durationMs: 4000,
    },
    {
      cfFetcher: async () => {
        throw new Error("HTTP 429: Daily free neuron quota reached");
      },
      geminiPoster: async (_key, payload) => {
        if (payload.model === "models/gemini-3.5-transcribe") {
          return {
            output_text: "Abhi dekho",
            steps: [
              {
                content: [
                  {
                    annotations: [
                      { type: "word_info", text: "Abhi", start_offset: "0.2s", end_offset: "0.6s" },
                      { type: "word_info", text: "dekho", start_offset: "0.7s", end_offset: "1.2s" },
                    ],
                  },
                ],
              },
            ],
          };
        }
        return {
          output_text: JSON.stringify({
            spans: [{ startIdx: 0, endIdx: 1, text: "अभी देखो" }],
          }),
        };
      },
    },
  );

  assert.equal(result.modelPipeline, "gemini-3.5-transcribe+gemini-3.5-flash-lite");
  assert.equal(result.transcript, "अभी देखो");
  assert.equal(result.words[0].startMs, 200);
  assert.equal(result.words[1].endMs, 1200);
});

test("translateCuesWithGeminiFlashLite translates cues while locking cue timestamps", async () => {
  const out = await translateCuesWithGeminiFlashLite(
    {
      apiKey: "gem_key",
      targetLanguageCode: "en",
      cues: [
        { id: "c1", text: "नमस्ते दोस्तों", startMs: 100, endMs: 1400 },
        { id: "c2", text: "वीडियो शुरू करें", startMs: 1500, endMs: 3200 },
      ],
    },
    {
      geminiPoster: async () => ({
        output_text: JSON.stringify({
          items: [
            { index: 0, text: "Hello friends" },
            { index: 1, text: "Let's start the video" },
          ],
        }),
      }),
    },
  );

  assert.equal(out.length, 2);
  assert.equal(out[0].id, "c1");
  assert.equal(out[0].text, "Hello friends");
  assert.equal(out[0].startMs, 100);
  assert.equal(out[0].endMs, 1400);
  assert.equal(out[1].text, "Let's start the video");
  assert.equal(out[1].words.length, 4);
});

test("applyRefinedSpans keeps monotonic bounds on edited text", () => {
  const polished = applyRefinedSpans(
    [
      { word: "cap", startMs: 100, endMs: 400 },
      { word: "bitz", startMs: 420, endMs: 800 },
    ],
    [{ startIdx: 0, endIdx: 1, text: "CapBitz AI" }],
  );
  assert.deepEqual(
    polished.map((w) => w.word),
    ["CapBitz", "AI"],
  );
  assert.equal(polished[0].startMs, 100);
  assert.equal(polished[1].endMs, 800);
});

class InMemoryWalletStore {
  constructor() {
    this.users = new Map();
    this.txns = new Map();
  }

  async runTransaction(fn) {
    const ctx = {
      getUserDoc: async (uid) => {
        const d = this.users.get(uid);
        return d ? { ...d } : null;
      },
      setUserDoc: async (uid, doc) => {
        this.users.set(uid, { ...doc });
      },
      hasTransaction: async (uid, txnId) => {
        return this.txns.has(`${uid}/${txnId}`);
      },
      getTransaction: async (uid, txnId) => {
        const rec = this.txns.get(`${uid}/${txnId}`);
        return rec ? { ...rec, usedChunkIndices: rec.usedChunkIndices ? [...rec.usedChunkIndices] : undefined } : null;
      },
      putTransaction: async (uid, txnId, record) => {
        this.txns.set(`${uid}/${txnId}`, {
          ...record,
          usedChunkIndices: record.usedChunkIndices
            ? [...record.usedChunkIndices]
            : undefined,
        });
      },
    };
    return fn(ctx);
  }
}

test("wallet sync grants 20 starter tokens and +10 daily deposit once per UTC day", async () => {
  const store = new InMemoryWalletStore();
  const day1 = Date.UTC(2026, 11, 17, 10, 0);
  const w1 = await syncUserWalletInStore(store, {
    uid: "u1",
    email: "a@b.com",
    nowMs: day1,
  });
  assert.equal(w1.credits, 20);
  assert.equal(w1.starterGranted, true);
  assert.equal(w1.isProSubscribed, false);

  // Same day sync does not double-grant.
  const w1SameDay = await syncUserWalletInStore(store, {
    uid: "u1",
    email: "a@b.com",
    nowMs: day1 + 3600_000,
  });
  assert.equal(w1SameDay.credits, 20);
  assert.equal(w1SameDay.dailyCreditedToday, false);

  // Next UTC day adds +10 daily deposit once.
  const day2 = Date.UTC(2026, 11, 18, 9, 0);
  const w2 = await syncUserWalletInStore(store, {
    uid: "u1",
    email: "a@b.com",
    nowMs: day2,
  });
  assert.equal(w2.credits, 30);
  assert.equal(w2.dailyCreditedToday, true);
});

test("wallet reserves duration-tiered tokens and auto-refunds on ASR failure", async () => {
  const store = new InMemoryWalletStore();
  const nowMs = Date.UTC(2026, 11, 17, 10, 0);
  assert.equal(tokensForDurationMs(5 * 60_000), 5);
  assert.equal(tokensForDurationMs(20 * 60_000), 10);
  assert.equal(tokensForDurationMs(45 * 60_000), 20);
  assert.equal(tokensForDurationMs(75 * 60_000), 35);

  // Reserve 20 tokens on 20 starter credits.
  const res1 = await reserveTranscriptionTokensInStore(store, {
    uid: "u2",
    email: "c@d.com",
    durationMs: 45 * 60_000,
    nowMs,
  });
  assert.equal(res1.allowed, true);
  assert.equal(res1.chargedTokens, 20);
  assert.equal(res1.remainingCredits, 0);

  // Second request blocked when credits == 0.
  const res2 = await reserveTranscriptionTokensInStore(store, {
    uid: "u2",
    email: "c@d.com",
    durationMs: 5 * 60_000,
    nowMs: nowMs + 1000,
  });
  assert.equal(res2.allowed, false);
  assert.equal(res2.remainingCredits, 0);

  // Refund restores exact 20 tokens and idempotency blocks double refund.
  await refundTranscriptionTokensInStore(store, {
    uid: "u2",
    chargedTokens: 20,
    reservationTxnId: res1.reservationTxnId,
    reason: "ASR timeout",
    nowMs: nowMs + 2000,
  });
  const afterRefund = await refundTranscriptionTokensInStore(store, {
    uid: "u2",
    chargedTokens: 20,
    reservationTxnId: res1.reservationTxnId,
    reason: "ASR timeout",
    nowMs: nowMs + 3000,
  });
  assert.equal(afterRefund, 20);
});

test("wallet grants +5 ad reward with replay protection and enforces daily cap", async () => {
  const store = new InMemoryWalletStore();
  const nowMs = Date.UTC(2026, 11, 17, 11, 0);

  const r1 = await grantAdRewardInStore(store, {
    uid: "u3",
    email: "e@f.com",
    rewardSessionId: "sess_1",
    nowMs,
  });
  assert.equal(r1.granted, true);
  assert.equal(r1.snapshot.credits, 25);
  assert.equal(r1.snapshot.adsWatchedToday, 1);

  // Replaying same rewardSessionId does not credit twice.
  const replay = await grantAdRewardInStore(store, {
    uid: "u3",
    email: "e@f.com",
    rewardSessionId: "sess_1",
    nowMs: nowMs + 1000,
  });
  assert.equal(replay.granted, false);
  assert.equal(replay.snapshot.credits, 25);

  for (let i = 2; i <= MAX_DAILY_REWARDED_ADS; i++) {
    const next = await grantAdRewardInStore(store, {
      uid: "u3",
      email: "e@f.com",
      rewardSessionId: `sess_${i}`,
      nowMs: nowMs + i * 1000,
    });
    assert.equal(next.granted, true);
  }

  const capped = await grantAdRewardInStore(store, {
    uid: "u3",
    email: "e@f.com",
    rewardSessionId: "sess_over",
    nowMs: nowMs + 99_000,
  });
  assert.equal(capped.granted, false);
  assert.equal(capped.snapshot.adsWatchedToday, MAX_DAILY_REWARDED_ADS);
});

test("wallet applies Play Billing 100-token pack and Pro subscription idempotently", async () => {
  const store = new InMemoryWalletStore();
  const nowMs = Date.UTC(2026, 11, 17, 12, 0);

  const pack = await applyPlayPurchaseInStore(store, {
    uid: "u4",
    email: "pro@capbitz.app",
    productId: PRODUCT_IDS.tokens100,
    purchaseToken: "tok_abc_123",
    nowMs,
  });
  assert.equal(pack.applied, true);
  assert.equal(pack.snapshot.credits, 120);

  // Duplicate purchaseToken rejected idempotently.
  const dup = await applyPlayPurchaseInStore(store, {
    uid: "u4",
    email: "pro@capbitz.app",
    productId: PRODUCT_IDS.tokens100,
    purchaseToken: "tok_abc_123",
    nowMs: nowMs + 1000,
  });
  assert.equal(dup.duplicate, true);
  assert.equal(dup.snapshot.credits, 120);

  const pro = await applyPlayPurchaseInStore(store, {
    uid: "u4",
    email: "pro@capbitz.app",
    productId: PRODUCT_IDS.proYearly,
    purchaseToken: "sub_yr_999",
    nowMs: nowMs + 2000,
  });
  assert.equal(pro.applied, true);
  assert.equal(pro.snapshot.isProSubscribed, true);
  assert.equal(pro.snapshot.proPlanId, PRODUCT_IDS.proYearly);

  // Pro users reserve 0 tokens.
  const res = await reserveTranscriptionTokensInStore(store, {
    uid: "u4",
    email: "pro@capbitz.app",
    durationMs: 90 * 60_000,
    nowMs: nowMs + 3000,
  });
  assert.equal(res.allowed, true);
  assert.equal(res.chargedTokens, 0);
  assert.equal(res.isProSubscribed, true);
});

test("multi-chunk transcription charges totalDurationMs once on chunk 0 and guards chunk replay", async () => {
  const store = new InMemoryWalletStore();
  const nowMs = Date.UTC(2026, 11, 17, 13, 0);
  const totalDurationMs = 25 * 60_000; // 10 tokens across 3 chunks

  const c0 = await reserveTranscriptionTokensInStore(store, {
    uid: "u5",
    email: "chunk@capbitz.app",
    durationMs: 12 * 60_000,
    jobId: "job_multi_1",
    chunkIndex: 0,
    totalChunks: 3,
    totalDurationMs,
    nowMs,
  });
  assert.equal(c0.allowed, true);
  assert.equal(c0.chargedTokens, 10);
  assert.equal(c0.remainingCredits, 10);

  const c1 = await reserveTranscriptionTokensInStore(store, {
    uid: "u5",
    email: "chunk@capbitz.app",
    durationMs: 12 * 60_000,
    jobId: "job_multi_1",
    chunkIndex: 1,
    totalChunks: 3,
    totalDurationMs,
    nowMs: nowMs + 5000,
  });
  assert.equal(c1.allowed, true);
  assert.equal(c1.chargedTokens, 0);
  assert.equal(c1.refundableTokens, 10);
  assert.equal(c1.remainingCredits, 10);

  // Replaying chunk 1 must be denied.
  const c1Replay = await reserveTranscriptionTokensInStore(store, {
    uid: "u5",
    email: "chunk@capbitz.app",
    durationMs: 12 * 60_000,
    jobId: "job_multi_1",
    chunkIndex: 1,
    totalChunks: 3,
    totalDurationMs,
    nowMs: nowMs + 6000,
  });
  assert.equal(c1Replay.allowed, false);

  // Failure on chunk 1 auto-refunds parent job once and blocks later chunk 2.
  const refundedBalance = await refundTranscriptionTokensInStore(store, {
    uid: "u5",
    chargedTokens: c1.refundableTokens,
    reservationTxnId: c1.reservationTxnId,
    reason: "Cloudflare timeout",
    nowMs: nowMs + 7000,
  });
  assert.equal(refundedBalance, 20);

  const c2AfterRefund = await reserveTranscriptionTokensInStore(store, {
    uid: "u5",
    email: "chunk@capbitz.app",
    durationMs: 60_000,
    jobId: "job_multi_1",
    chunkIndex: 2,
    totalChunks: 3,
    totalDurationMs,
    nowMs: nowMs + 8000,
  });
  assert.equal(c2AfterRefund.allowed, false);
});

class InMemoryGuardStore {
  constructor() {
    this.budget = null;
    this.users = new Map();
    this.entitlements = new Map();
  }

  async runTransaction(fn) {
    const ctx = {
      getGlobalBudget: async () => (this.budget ? { ...this.budget } : null),
      setGlobalBudget: async (doc) => {
        this.budget = { ...doc };
      },
      getUserRateLimit: async (uid) => {
        const d = this.users.get(uid);
        return d ? { ...d } : null;
      },
      setUserRateLimit: async (uid, doc) => {
        this.users.set(uid, { ...doc });
      },
      getUserEntitlement: async (uid) =>
        this.entitlements.get(uid) ?? { isProActive: false },
    };
    return fn(ctx);
  }
}

test("runFreeTierTranscription stops retry storms on Gemini 429 and skips cooling-down providers", async () => {
  let geminiCalls = 0;
  let cfCalls = 0;
  const quotaEvents = [];

  await assert.rejects(
    runFreeTierTranscription(
      {
        cloudflareAccountId: "",
        cloudflareApiToken: "",
        geminiApiKey: "gem_key",
        audioBase64: "AAAA",
        mimeType: "audio/m4a",
        languageCode: "hi",
        durationMs: 5000,
      },
      {
        geminiPoster: async () => {
          geminiCalls++;
          throw new Error("HTTP 429: RESOURCE_EXHAUSTED daily quota");
        },
        onProviderQuotaError: (provider, msg) => {
          quotaEvents.push({ provider, msg });
        },
      },
    ),
    /429/,
  );

  // Critical burnout guard: NEVER retries language_codes=[] when Gemini returned 429!
  assert.equal(geminiCalls, 1);
  assert.equal(quotaEvents.length, 1);
  assert.equal(quotaEvents[0].provider, "gemini");
  assert.equal(isQuotaOrRateLimitError(new Error("HTTP 429")), true);

  // When skipCloudflare=true (circuit breaker tripped), Cloudflare is bypassed cleanly.
  const res = await runFreeTierTranscription(
    {
      cloudflareAccountId: "cf_acc",
      cloudflareApiToken: "cf_tok",
      geminiApiKey: "gem_key",
      audioBase64: "AAAA",
      mimeType: "audio/m4a",
      languageCode: "hi",
      durationMs: 4000,
    },
    {
      skipCloudflare: true,
      cfFetcher: async () => {
        cfCalls++;
        throw new Error("Should not hit Cloudflare when circuit breaker is open");
      },
      geminiPoster: async () => ({
        output_text: "नमस्ते",
        steps: [
          {
            content: [
              {
                annotations: [
                  { type: "word_info", text: "नमस्ते", start_offset: "0.1s", end_offset: "0.8s" },
                ],
              },
            ],
          },
        ],
      }),
    },
  );
  assert.equal(cfCalls, 0);
  assert.equal(res.transcript, "नमस्ते");
});

test("burnout guard enforces cooldown, fair-use caps, RPM ceiling, translate quota, and shared circuit breakers", async () => {
  const guardStore = new InMemoryGuardStore();
  const baseMs = Date.UTC(2026, 11, 17, 14, 0);

  // Emergency kill-switch blocks immediately.
  const paused = await preflightAsrGuardInStore(guardStore, {
    uid: "u_guard",
    durationMs: 60_000,
    hasCloudflare: true,
    hasGemini: true,
    nowMs: baseMs,
    policy: { disabled: true },
  });
  assert.equal(paused.allowed, false);

  // First ASR job passes.
  const g1 = await preflightAsrGuardInStore(guardStore, {
    uid: "u_guard",
    durationMs: 60_000,
    hasCloudflare: true,
    hasGemini: true,
    nowMs: baseMs,
  });
  assert.equal(g1.allowed, true);

  // Follow-up job within 4s cooldown is rejected.
  const gBurst = await preflightAsrGuardInStore(guardStore, {
    uid: "u_guard",
    durationMs: 60_000,
    hasCloudflare: true,
    hasGemini: true,
    nowMs: baseMs + 1500,
  });
  assert.equal(gBurst.allowed, false);
  assert.ok(gBurst.reason.includes("wait"));

  // Multi-chunk follow-up (chunkIndex=1) within the same job bypasses 4s cooldown and doesn't double-count job minutes.
  const gChunk1 = await preflightAsrGuardInStore(guardStore, {
    uid: "u_guard",
    durationMs: 60_000,
    chunkIndex: 1,
    hasCloudflare: true,
    hasGemini: true,
    nowMs: baseMs + 1600,
  });
  assert.equal(gChunk1.allowed, true);

  // Rollback releases job slot if reservation failed or ASR errored cleanly.
  await rollbackAsrBudgetInStore(guardStore, {
    uid: "u_guard",
    durationMs: 60_000,
    nowMs: baseMs + 2000,
  });
  assert.equal(guardStore.users.get("u_guard").asrJobsToday, 0);

  // TranslateCaptions enforces cue cap, cooldown, and daily free quota.
  const tTooBig = await preflightTranslateGuardInStore(guardStore, {
    uid: "u_guard",
    cueCount: 250,
    totalChars: 2000,
    nowMs: baseMs,
  });
  assert.equal(tTooBig.allowed, false);

  const t1 = await preflightTranslateGuardInStore(guardStore, {
    uid: "u_guard",
    cueCount: 10,
    totalChars: 300,
    nowMs: baseMs,
    policy: { maxUserDailyTranslatesFree: 1 },
  });
  assert.equal(t1.allowed, true);

  const tDailyCap = await preflightTranslateGuardInStore(guardStore, {
    uid: "u_guard",
    cueCount: 10,
    totalChars: 300,
    nowMs: baseMs + 10_000,
    policy: { maxUserDailyTranslatesFree: 1 },
  });
  assert.equal(tDailyCap.allowed, false);

  // Recording Cloudflare + Gemini quota trips closes both circuit breakers cleanly.
  await recordProviderQuotaTripInStore(guardStore, {
    provider: "cloudflare",
    errorMessage: "HTTP 429 Daily free neuron quota exhausted",
    nowMs: baseMs + 20_000,
  });
  await recordProviderQuotaTripInStore(guardStore, {
    provider: "gemini",
    errorMessage: "HTTP 429 RESOURCE_EXHAUSTED",
    nowMs: baseMs + 20_000,
  });

  const tripped = await preflightAsrGuardInStore(guardStore, {
    uid: "u_other",
    durationMs: 60_000,
    hasCloudflare: true,
    hasGemini: true,
    nowMs: baseMs + 25_000,
  });
  assert.equal(tripped.allowed, false);
  assert.equal(tripped.skipCloudflare, true);
  assert.equal(tripped.skipGemini, true);
});
