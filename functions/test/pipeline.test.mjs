import test from "node:test";
import assert from "node:assert/strict";
import {
  applyRefinedSpans,
  extractCloudflareTimedWords,
  parseVttToTimedWords,
  runFreeTierTranscription,
  toWhisperLanguageCode,
} from "../lib/transcribe_pipeline.js";

test("toWhisperLanguageCode maps hinglish to hi and leaves auto undefined", () => {
  assert.equal(toWhisperLanguageCode("hinglish"), "hi");
  assert.equal(toWhisperLanguageCode("auto"), undefined);
  assert.equal(toWhisperLanguageCode("en-US"), "en");
  assert.equal(toWhisperLanguageCode("mr"), "mr");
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

test("runFreeTierTranscription uses Cloudflare first and polishes Hinglish via text-only Flash-Lite", async () => {
  const calls = [];
  const result = await runFreeTierTranscription(
    {
      cloudflareAccountId: "cf_acc",
      cloudflareApiToken: "cf_tok",
      geminiApiKey: "gem_key",
      audioBase64: "AAAA",
      mimeType: "audio/m4a",
      languageCode: "hinglish",
      durationMs: 3000,
    },
    {
      cfFetcher: async (url) => {
        calls.push(url);
        return {
          success: true,
          result: {
            text: "नमस्ते दोस्तों",
            segments: [{ start: 0.1, end: 1.5, text: "नमस्ते दोस्तों" }],
            transcription_info: { language: "hi" },
          },
        };
      },
      geminiPoster: async (_key, payload) => {
        calls.push(String(payload.model));
        return {
          output_text: JSON.stringify({
            spans: [{ startIdx: 0, endIdx: 1, text: "Namaste dosto!" }],
          }),
        };
      },
    },
  );

  assert.equal(calls[0].includes("cf_acc"), true);
  assert.equal(calls[1], "gemini-3.5-flash-lite");
  assert.equal(result.modelPipeline, "cf-whisper-large-v3-turbo+gemini-3.5-flash-lite");
  assert.equal(result.transcript, "Namaste dosto!");
  assert.deepEqual(
    result.words.map((w) => w.word),
    ["Namaste", "dosto!"],
  );
  assert.equal(result.words[0].startMs, 100);
  assert.equal(result.words[1].endMs, 1500);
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
