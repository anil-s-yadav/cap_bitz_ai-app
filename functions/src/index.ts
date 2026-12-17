import { onCall, HttpsError } from "firebase-functions/v2/https";
// Phase 4 Secret Manager upgrade: uncomment defineSecret when locking billing-era keys:
// import { defineSecret } from "firebase-functions/params";
import { initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import {
  CaptionCueInput,
  isQuotaOrRateLimitError,
  runFreeTierTranscription,
  translateCuesWithGeminiFlashLite,
} from "./transcribe_pipeline.js";
import {
  FirestoreGuardStore,
  MAX_CHUNK_DURATION_MS,
  MAX_TOTAL_DURATION_MS,
  MAX_TRANSLATE_CHARS,
  MAX_TRANSLATE_CUES,
  preflightAsrGuardInStore,
  preflightTranslateGuardInStore,
  recordProviderQuotaTripInStore,
  rollbackAsrBudgetInStore,
} from "./burnout_guard.js";
import {
  FirestoreWalletStore,
  PRODUCT_CATALOG,
  applyPlayPurchaseInStore,
  grantAdRewardInStore,
  refundTranscriptionTokensInStore,
  reserveTranscriptionTokensInStore,
  syncUserWalletInStore,
  tokensForDurationMs,
} from "./wallet.js";

initializeApp();
const db = getFirestore();
const walletStore = new FirestoreWalletStore(db);
const guardStore = new FirestoreGuardStore(db);

// const geminiApiKeySecret = defineSecret("CAPBITZ_GEMINI_API_KEY");
// const cloudflareTokenSecret = defineSecret("CLOUDFLARE_API_TOKEN");

const MAX_AUDIO_BASE64_LENGTH = 18 * 1024 * 1024; // ~13.5 MB binary m4a

function assertNonAnonymousGoogleAuth(
  auth:
    | {
        uid: string;
        token?: { email?: string; firebase?: { sign_in_provider?: string } };
      }
    | undefined,
): { uid: string; email: string } {
  if (!auth) {
    throw new HttpsError(
      "unauthenticated",
      "Google Sign-In is required to use Bitz AI.",
    );
  }
  const signInProvider = auth.token?.firebase?.sign_in_provider;
  if (signInProvider === "anonymous") {
    throw new HttpsError(
      "permission-denied",
      "Anonymous sign-in is disabled. Please sign in with Google.",
    );
  }
  return {
    uid: auth.uid,
    email: typeof auth.token?.email === "string" ? auth.token.email : "",
  };
}

/**
 * Syncs the signed-in Google user's server-side Firestore wallet (starter grant,
 * daily +10 free refill, Pro expiry check, and daily rewarded-ad counter).
 */
export const syncUserWallet = onCall(
  {
    region: "us-central1",
    timeoutSeconds: 30,
    memory: "256MiB",
    maxInstances: 10,
    enforceAppCheck: process.env.ENFORCE_APP_CHECK === "true",
    consumeAppCheckToken: false,
  },
  async (request) => {
    const { uid, email } = assertNonAnonymousGoogleAuth(request.auth);
    return syncUserWalletInStore(walletStore, { uid, email });
  },
);

/**
 * Grants +5 tokens after watching a Rewarded Ad (server-enforced daily cap &
 * session idempotency via Firestore transaction).
 */
export const grantAdReward = onCall(
  {
    region: "us-central1",
    timeoutSeconds: 30,
    memory: "256MiB",
    maxInstances: 10,
    enforceAppCheck: process.env.ENFORCE_APP_CHECK === "true",
    consumeAppCheckToken: false,
  },
  async (request) => {
    const { uid, email } = assertNonAnonymousGoogleAuth(request.auth);
    const body = (request.data ?? {}) as Record<string, unknown>;
    const rewardSessionId =
      typeof body.rewardSessionId === "string" && body.rewardSessionId.trim()
        ? body.rewardSessionId.trim()
        : undefined;

    const result = await grantAdRewardInStore(walletStore, {
      uid,
      email,
      rewardSessionId,
    });
    if (!result.granted) {
      throw new HttpsError(
        "resource-exhausted",
        result.reason ?? "Could not grant ad reward right now.",
      );
    }
    return result;
  },
);

/**
 * Validates and credits a Google Play Billing purchase (100 Tokens Pack or
 * Monthly / Yearly CapBitz Pro subscription) idempotently in Firestore.
 */
export const verifyAndApplyPurchase = onCall(
  {
    region: "us-central1",
    timeoutSeconds: 30,
    memory: "256MiB",
    maxInstances: 10,
    enforceAppCheck: process.env.ENFORCE_APP_CHECK === "true",
    consumeAppCheckToken: false,
  },
  async (request) => {
    const { uid, email } = assertNonAnonymousGoogleAuth(request.auth);
    const body = (request.data ?? {}) as Record<string, unknown>;
    const productId =
      typeof body.productId === "string" ? body.productId.trim() : "";
    const purchaseToken =
      typeof body.purchaseToken === "string" ? body.purchaseToken.trim() : "";

    if (!productId || !PRODUCT_CATALOG[productId]) {
      throw new HttpsError("invalid-argument", "Unknown Play Billing product.");
    }
    if (!purchaseToken) {
      throw new HttpsError("invalid-argument", "Missing Play purchase token.");
    }

    // Phase 4 Play Console release hook: add server-to-server Google Play
    // Developer API (`androidpublisher.purchases.*`) validation here using a
    // Secret Manager service account once published on Google Play Console.

    return applyPlayPurchaseInStore(walletStore, {
      uid,
      email,
      productId,
      purchaseToken,
    });
  },
);

/**
 * Bitz AI Cloud ASR + Cross-Language Subtitle endpoint with atomic server-side
 * Firestore token reservation and automatic refund on error.
 */
export const transcribeAudio = onCall(
  {
    region: "us-central1",
    timeoutSeconds: 300,
    memory: "512MiB",
    maxInstances: 10,
    enforceAppCheck: process.env.ENFORCE_APP_CHECK === "true",
    consumeAppCheckToken: false,
  },
  async (request) => {
    const { uid, email } = assertNonAnonymousGoogleAuth(request.auth);

    const body = (request.data ?? {}) as Record<string, unknown>;
    const audioBase64 =
      typeof body.audioBase64 === "string" ? body.audioBase64.trim() : "";
    const mimeType =
      typeof body.mimeType === "string" && body.mimeType.trim()
        ? body.mimeType.trim()
        : "audio/m4a";
    const languageCode =
      typeof body.languageCode === "string" && body.languageCode.trim()
        ? body.languageCode.trim()
        : "auto";
    const durationMs =
      typeof body.durationMs === "number" && Number.isFinite(body.durationMs)
        ? Math.max(500, Math.round(body.durationMs))
        : 60_000;
    const requestId =
      typeof body.requestId === "string" ? body.requestId.trim() : undefined;
    const jobId =
      typeof body.jobId === "string" ? body.jobId.trim() : undefined;
    const chunkIndex =
      typeof body.chunkIndex === "number" && Number.isFinite(body.chunkIndex)
        ? Math.max(0, Math.round(body.chunkIndex))
        : undefined;
    const totalChunks =
      typeof body.totalChunks === "number" && Number.isFinite(body.totalChunks)
        ? Math.max(1, Math.round(body.totalChunks))
        : undefined;
    const totalDurationMs =
      typeof body.totalDurationMs === "number" &&
      Number.isFinite(body.totalDurationMs)
        ? Math.max(durationMs, Math.round(body.totalDurationMs))
        : undefined;

    if (!audioBase64) {
      throw new HttpsError(
        "invalid-argument",
        "Missing extracted audio payload.",
      );
    }
    if (audioBase64.length > MAX_AUDIO_BASE64_LENGTH) {
      throw new HttpsError(
        "invalid-argument",
        "Audio chunk too large. Split longer clips into shorter chunks.",
      );
    }
    if (durationMs > MAX_CHUNK_DURATION_MS) {
      throw new HttpsError(
        "invalid-argument",
        "Audio chunk exceeds 15-minute maximum.",
      );
    }
    if ((totalDurationMs ?? durationMs) > MAX_TOTAL_DURATION_MS) {
      throw new HttpsError(
        "invalid-argument",
        "Video exceeds 2-hour maximum transcription limit.",
      );
    }

    const cloudflareAccountId = (process.env.CLOUDFLARE_ACCOUNT_ID ?? "").trim();
    const cloudflareApiToken = (process.env.CLOUDFLARE_API_TOKEN ?? "").trim();
    const geminiApiKey = (
      process.env.CAPBITZ_GEMINI_API_KEY ??
      process.env.GEMINI_API_KEY ??
      ""
    ).trim();

    const hasCloudflare =
      cloudflareAccountId.length > 0 && cloudflareApiToken.length > 0;
    const hasGemini = geminiApiKey.length > 0;

    if (!hasCloudflare && !hasGemini) {
      throw new HttpsError(
        "failed-precondition",
        "Configure CLOUDFLARE_ACCOUNT_ID + CLOUDFLARE_API_TOKEN and/or CAPBITZ_GEMINI_API_KEY in functions/.env and redeploy.",
      );
    }

    // API Burnout Guard BEFORE wallet charge: rate cooldown, daily fair-use,
    // global RPM ceiling, and upstream provider circuit breakers.
    const guard = await preflightAsrGuardInStore(guardStore, {
      uid,
      durationMs,
      totalDurationMs,
      chunkIndex,
      hasCloudflare,
      hasGemini,
    });
    if (!guard.allowed) {
      throw new HttpsError(
        "resource-exhausted",
        guard.reason ??
          "Bitz AI servers are cooling down after peak demand. Please try again shortly.",
      );
    }

    // Atomic Firestore wallet check + reservation BEFORE calling external ASR:
    const reservation = await reserveTranscriptionTokensInStore(walletStore, {
      uid,
      email,
      durationMs,
      requestId,
      jobId,
      chunkIndex,
      totalChunks,
      totalDurationMs,
    });
    if (!reservation.allowed) {
      await rollbackAsrBudgetInStore(guardStore, {
        uid,
        durationMs,
        totalDurationMs,
        chunkIndex,
      });
      const needed = tokensForDurationMs(totalDurationMs ?? durationMs);
      throw new HttpsError(
        "resource-exhausted",
        reservation.denyReason ??
          `Need ${needed} tokens to transcribe (${reservation.remainingCredits} remaining). Watch an ad (+5) or upgrade to Pro.`,
      );
    }

    try {
      const result = await runFreeTierTranscription(
        {
          cloudflareAccountId,
          cloudflareApiToken,
          geminiApiKey,
          audioBase64,
          mimeType,
          languageCode,
          durationMs,
        },
        {
          skipCloudflare: guard.skipCloudflare,
          skipGemini: guard.skipGemini,
          onProviderQuotaError: (provider, msg) =>
            recordProviderQuotaTripInStore(guardStore, {
              provider,
              errorMessage: msg,
            }),
        },
      );

      return {
        transcript: result.transcript,
        words: result.words,
        detectedLanguage: result.detectedLanguage,
        modelPipeline: result.modelPipeline,
        chargedTokens: reservation.chargedTokens,
        remainingCredits: reservation.remainingCredits,
        isProSubscribed: reservation.isProSubscribed,
      };
    } catch (error) {
      // Auto-refund reserved tokens and release unused budget slot on ASR failure.
      await Promise.all([
        refundTranscriptionTokensInStore(walletStore, {
          uid,
          chargedTokens: reservation.refundableTokens,
          reservationTxnId: reservation.reservationTxnId,
          reason:
            error instanceof Error
              ? error.message
              : "Cloud transcription failed.",
        }),
        rollbackAsrBudgetInStore(guardStore, {
          uid,
          durationMs,
          totalDurationMs,
          chunkIndex,
        }),
      ]);
      const message =
        error instanceof Error ? error.message : "Cloud transcription failed.";
      if (isQuotaOrRateLimitError(error)) {
        throw new HttpsError(
          "resource-exhausted",
          "Bitz AI servers are cooling down after peak quota traffic. Any charged tokens were refunded — retry in a few minutes.",
        );
      }
      throw new HttpsError("internal", message);
    }
  },
);

/**
 * Instant text-only caption translation endpoint for switching subtitle language
 * directly inside the Caption Editor without re-uploading audio.
 */
export const translateCaptions = onCall(
  {
    region: "us-central1",
    timeoutSeconds: 120,
    memory: "256MiB",
    maxInstances: 10,
    enforceAppCheck: process.env.ENFORCE_APP_CHECK === "true",
    consumeAppCheckToken: false,
  },
  async (request) => {
    const { uid } = assertNonAnonymousGoogleAuth(request.auth);

    const body = (request.data ?? {}) as Record<string, unknown>;
    const targetLanguageCode =
      typeof body.targetLanguageCode === "string" &&
      body.targetLanguageCode.trim()
        ? body.targetLanguageCode.trim()
        : "en";
    const rawCues = Array.isArray(body.cues) ? body.cues : [];

    const cues: CaptionCueInput[] = [];
    let totalChars = 0;
    for (const item of rawCues) {
      if (!item || typeof item !== "object") continue;
      const obj = item as Record<string, unknown>;
      const id = typeof obj.id === "string" ? obj.id : `cue_${cues.length}`;
      const text = typeof obj.text === "string" ? obj.text.trim() : "";
      const startMs =
        typeof obj.startMs === "number" && Number.isFinite(obj.startMs)
          ? Math.max(0, Math.round(obj.startMs))
          : 0;
      const endMs =
        typeof obj.endMs === "number" && Number.isFinite(obj.endMs)
          ? Math.max(startMs + 60, Math.round(obj.endMs))
          : startMs + 1000;
      if (text) {
        cues.push({ id, text, startMs, endMs });
        totalChars += text.length;
      }
    }

    if (cues.length === 0) {
      return { cues: [] };
    }
    if (cues.length > MAX_TRANSLATE_CUES || totalChars > MAX_TRANSLATE_CHARS) {
      throw new HttpsError(
        "invalid-argument",
        `Translation request too large (max ${MAX_TRANSLATE_CUES} cues / ${MAX_TRANSLATE_CHARS} characters).`,
      );
    }

    const geminiApiKey = (
      process.env.CAPBITZ_GEMINI_API_KEY ??
      process.env.GEMINI_API_KEY ??
      ""
    ).trim();
    if (!geminiApiKey) {
      throw new HttpsError(
        "failed-precondition",
        "CAPBITZ_GEMINI_API_KEY is required for instant caption translation.",
      );
    }

    const guard = await preflightTranslateGuardInStore(guardStore, {
      uid,
      cueCount: cues.length,
      totalChars,
    });
    if (!guard.allowed) {
      throw new HttpsError(
        "resource-exhausted",
        guard.reason ??
          "Translation quota is cooling down. Please retry shortly.",
      );
    }

    try {
      const translated = await translateCuesWithGeminiFlashLite({
        apiKey: geminiApiKey,
        cues,
        targetLanguageCode,
      });
      return { cues: translated };
    } catch (error) {
      const message =
        error instanceof Error ? error.message : "Caption translation failed.";
      if (isQuotaOrRateLimitError(error)) {
        await recordProviderQuotaTripInStore(guardStore, {
          provider: "gemini",
          errorMessage: message,
        });
        throw new HttpsError(
          "resource-exhausted",
          "Translation service is cooling down after peak quota traffic. Please try again in a few minutes.",
        );
      }
      throw new HttpsError("internal", message);
    }
  },
);
