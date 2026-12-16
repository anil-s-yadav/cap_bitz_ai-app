import { onCall, HttpsError } from "firebase-functions/v2/https";
import { defineSecret } from "firebase-functions/params";
import { initializeApp } from "firebase-admin/app";
import { runHighAccuracyTranscription } from "./transcribe_pipeline.js";

initializeApp();

const geminiApiKey = defineSecret("GEMINI_API_KEY");

const MAX_AUDIO_BASE64_LENGTH = 18 * 1024 * 1024; // ~13.5 MB binary m4a

/**
 * Cloud ASR endpoint aligned with CapBitz Phase 4 security:
 * - Enforces Firebase Auth session (Anonymous Auth in Phase 1 -> Google Sign-In in Phase 3)
 * - Enforces Firebase App Check (Play Integrity in release APK / Debug provider in dev)
 * - Runs 2-pass Gemini 3.5 Transcribe + Gemini 4 Hydrogen script/accuracy polish
 * - Phase 3 Firestore token-balance & Pro check slot ready below (currently free for Phase 1).
 */
export const transcribeAudio = onCall(
  {
    region: "us-central1",
    timeoutSeconds: 300,
    memory: "512MiB",
    secrets: [geminiApiKey],
    // Toggle enforceAppCheck to true once Play Integrity / Debug token is registered
    // in Firebase Console -> App Check (ready for Phase 4 zero-change hardening).
    enforceAppCheck: process.env.ENFORCE_APP_CHECK === "true",
    consumeAppCheckToken: false,
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Sign in required to transcribe audio.",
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

    const apiKey = geminiApiKey.value();
    if (!apiKey) {
      throw new HttpsError(
        "failed-precondition",
        "GEMINI_API_KEY secret is not configured on Firebase Functions.",
      );
    }

    // -------------------------------------------------------------------------
    // Phase 3 Billing / Token Hook (Commented out during Phase 1 Free Dev):
    // const uid = request.auth.uid;
    // await verifyAndReserveTokensInFirestore(uid, durationMs);
    // -------------------------------------------------------------------------

    try {
      const result = await runHighAccuracyTranscription({
        apiKey,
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
