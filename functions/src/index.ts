import { onCall, HttpsError } from "firebase-functions/v2/https";
// Phase 4 Secret Manager upgrade: uncomment defineSecret when locking billing-era keys:
// import { defineSecret } from "firebase-functions/params";
import { initializeApp } from "firebase-admin/app";
import { runFreeTierTranscription } from "./transcribe_pipeline.js";

initializeApp();

// const geminiApiKeySecret = defineSecret("CAPBITZ_GEMINI_API_KEY");
// const cloudflareTokenSecret = defineSecret("CLOUDFLARE_API_TOKEN");

const MAX_AUDIO_BASE64_LENGTH = 18 * 1024 * 1024; // ~13.5 MB binary m4a

/**
 * Bitz AI Cloud ASR endpoint (Phase 1 Free Tiers -> Phase 4 Monetization ready):
 * - Enforces Firebase Auth session (Anonymous Auth in Phase 1 -> Google Sign-In in Phase 3)
 * - Runs Dual Free-Tier Cascade:
 *   1) Cloudflare Workers AI (@cf/openai/whisper-large-v3-turbo, ~3.5 hrs/day free)
 *   2) Google AI Studio Free Tier fallback (gemini-3.5-transcribe + text-only gemini-3.5-flash-lite)
 * - Phase 3 Firestore token-balance & Pro check slots preserved in comments below.
 */
export const transcribeAudio = onCall(
  {
    region: "us-central1",
    timeoutSeconds: 300,
    memory: "512MiB",
    // secrets: [geminiApiKeySecret, cloudflareTokenSecret],
    // Toggle enforceAppCheck to true once Play Integrity / Debug token is registered
    // in Firebase Console -> App Check (ready for Phase 4 zero-change hardening).
    enforceAppCheck: process.env.ENFORCE_APP_CHECK === "true",
    consumeAppCheckToken: false,
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Google Sign-In is required to transcribe audio.",
      );
    }

    const signInProvider = request.auth.token?.firebase?.sign_in_provider;
    if (signInProvider === "anonymous") {
      throw new HttpsError(
        "permission-denied",
        "Anonymous sign-in is disabled. Please sign in with Google.",
      );
    }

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

    const cloudflareAccountId = (process.env.CLOUDFLARE_ACCOUNT_ID ?? "").trim();
    const cloudflareApiToken = (process.env.CLOUDFLARE_API_TOKEN ?? "").trim();
    const geminiApiKey = (process.env.CAPBITZ_GEMINI_API_KEY ?? "").trim();

    const hasCloudflare =
      cloudflareAccountId.length > 0 && cloudflareApiToken.length > 0;
    const hasGemini = geminiApiKey.length > 0;

    if (!hasCloudflare && !hasGemini) {
      throw new HttpsError(
        "failed-precondition",
        "Configure CLOUDFLARE_ACCOUNT_ID + CLOUDFLARE_API_TOKEN and/or CAPBITZ_GEMINI_API_KEY in functions/.env and redeploy.",
      );
    }

    // -------------------------------------------------------------------------
    // Phase 3 Billing / Token Hook (Commented out during Phase 1 Free Dev):
    // const uid = request.auth.uid;
    // await verifyAndReserveTokensInFirestore(uid, durationMs);
    // -------------------------------------------------------------------------

    try {
      const result = await runFreeTierTranscription({
        cloudflareAccountId,
        cloudflareApiToken,
        geminiApiKey,
        audioBase64,
        mimeType,
        languageCode,
        durationMs,
      });

      return {
        transcript: result.transcript,
        words: result.words,
        detectedLanguage: result.detectedLanguage,
        modelPipeline: result.modelPipeline,
      };
    } catch (error) {
      // -----------------------------------------------------------------------
      // Phase 3 Auto-Refund Hook on ASR failure:
      // await refundTokensInFirestore(request.auth.uid, durationMs);
      // -----------------------------------------------------------------------
      const message =
        error instanceof Error ? error.message : "Cloud transcription failed.";
      throw new HttpsError("internal", message);
    }
  },
);
