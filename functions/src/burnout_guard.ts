import { Firestore } from "firebase-admin/firestore";

export const ASR_COOLDOWN_MS = 4_000;
export const TRANSLATE_COOLDOWN_MS = 5_000;
export const MAX_CHUNK_DURATION_MS = 15 * 60 * 1000; // 15 min per chunk
export const MAX_TOTAL_DURATION_MS = 120 * 60 * 1000; // 2 hours per video
export const MAX_TRANSLATE_CUES = 180;
export const MAX_TRANSLATE_CHARS = 12_000;

export const DEFAULT_MAX_USER_DAILY_ASR_JOBS_FREE = 8;
export const DEFAULT_MAX_USER_DAILY_ASR_JOBS_PRO = 20;
export const DEFAULT_MAX_USER_DAILY_ASR_MINUTES_FREE = 35;
export const DEFAULT_MAX_USER_DAILY_ASR_MINUTES_PRO = 90;
export const DEFAULT_MAX_USER_DAILY_TRANSLATES_FREE = 15;
export const DEFAULT_MAX_USER_DAILY_TRANSLATES_PRO = 80;

export const DEFAULT_MAX_GLOBAL_DAILY_ASR_MINUTES = 240;
export const DEFAULT_MAX_GLOBAL_DAILY_TRANSLATES = 2_000;
export const DEFAULT_MAX_GLOBAL_RPM = 25;

export const CLOUDFLARE_COOLDOWN_MS = 15 * 60 * 1000;
export const GEMINI_RPM_COOLDOWN_MS = 3 * 60 * 1000;
export const GEMINI_DAILY_COOLDOWN_MS = 15 * 60 * 1000;

export interface SystemApiBudgetDoc {
  dayKey: string;
  globalAsrMinutes: number;
  globalTranslateCalls: number;
  minuteBucket: number;
  minuteRequestCount: number;
  cloudflareCooldownUntilMs: number;
  geminiCooldownUntilMs: number;
  updatedAtMs: number;
}

export interface UserRateLimitDoc {
  uid: string;
  dayKey: string;
  asrJobsToday: number;
  asrMinutesToday: number;
  translateCallsToday: number;
  lastAsrAtMs: number;
  lastTranslateAtMs: number;
  updatedAtMs: number;
}

export interface GuardUserEntitlement {
  isProActive: boolean;
}

export interface GuardTransactionContext {
  getGlobalBudget(): Promise<SystemApiBudgetDoc | null>;
  setGlobalBudget(doc: SystemApiBudgetDoc): Promise<void>;
  getUserRateLimit(uid: string): Promise<UserRateLimitDoc | null>;
  setUserRateLimit(uid: string, doc: UserRateLimitDoc): Promise<void>;
  getUserEntitlement(uid: string): Promise<GuardUserEntitlement>;
}

export interface GuardStoreAdapter {
  runTransaction<T>(fn: (tx: GuardTransactionContext) => Promise<T>): Promise<T>;
}

export class FirestoreGuardStore implements GuardStoreAdapter {
  constructor(private readonly db: Firestore) {}

  runTransaction<T>(fn: (tx: GuardTransactionContext) => Promise<T>): Promise<T> {
    return this.db.runTransaction(async (tx) => {
      const budgetRef = this.db.collection("system_guards").doc("api_budget");
      const ctx: GuardTransactionContext = {
        getGlobalBudget: async () => {
          const snap = await tx.get(budgetRef);
          return snap.exists ? (snap.data() as SystemApiBudgetDoc) : null;
        },
        setGlobalBudget: async (doc) => {
          tx.set(budgetRef, doc, { merge: false });
        },
        getUserRateLimit: async (uid) => {
          const snap = await tx.get(
            this.db.collection("rate_limits").doc(uid),
          );
          return snap.exists ? (snap.data() as UserRateLimitDoc) : null;
        },
        setUserRateLimit: async (uid, doc) => {
          tx.set(this.db.collection("rate_limits").doc(uid), doc, {
            merge: false,
          });
        },
        getUserEntitlement: async (uid) => {
          const snap = await tx.get(this.db.collection("users").doc(uid));
          if (!snap.exists) return { isProActive: false };
          const data = snap.data() as {
            isProSubscribed?: boolean;
            proExpiresAtMs?: number | null;
          };
          const nowMs = Date.now();
          const isPro =
            Boolean(data.isProSubscribed) &&
            (data.proExpiresAtMs == null || data.proExpiresAtMs >= nowMs);
          return { isProActive: isPro };
        },
      };
      return fn(ctx);
    });
  }
}

export interface GuardPolicyOverrides {
  disabled?: boolean;
  maxGlobalDailyAsrMinutes?: number;
  maxGlobalDailyTranslates?: number;
  maxGlobalRpm?: number;
  maxUserDailyAsrJobsFree?: number;
  maxUserDailyAsrJobsPro?: number;
  maxUserDailyAsrMinutesFree?: number;
  maxUserDailyAsrMinutesPro?: number;
  maxUserDailyTranslatesFree?: number;
  maxUserDailyTranslatesPro?: number;
}

export interface PreflightGuardResult {
  allowed: boolean;
  skipCloudflare: boolean;
  skipGemini: boolean;
  reason?: string;
  retryAfterSeconds?: number;
}

function readEnvPositiveInt(name: string, fallback: number): number {
  const raw = (process.env[name] ?? "").trim();
  if (!raw) return fallback;
  const n = Number.parseInt(raw, 10);
  return Number.isFinite(n) && n > 0 ? n : fallback;
}

function dayKeyUtc(nowMs: number): string {
  return new Date(nowMs).toISOString().slice(0, 10);
}

function normalizeGlobalBudget(
  existing: SystemApiBudgetDoc | null,
  nowMs: number,
): SystemApiBudgetDoc {
  const today = dayKeyUtc(nowMs);
  const minuteBucket = Math.floor(nowMs / 60_000);

  if (!existing) {
    return {
      dayKey: today,
      globalAsrMinutes: 0,
      globalTranslateCalls: 0,
      minuteBucket,
      minuteRequestCount: 0,
      cloudflareCooldownUntilMs: 0,
      geminiCooldownUntilMs: 0,
      updatedAtMs: nowMs,
    };
  }

  const sameDay = existing.dayKey === today;
  const sameMinute = existing.minuteBucket === minuteBucket;
  return {
    dayKey: today,
    globalAsrMinutes: sameDay ? Math.max(0, existing.globalAsrMinutes ?? 0) : 0,
    globalTranslateCalls: sameDay
      ? Math.max(0, existing.globalTranslateCalls ?? 0)
      : 0,
    minuteBucket,
    minuteRequestCount: sameMinute
      ? Math.max(0, existing.minuteRequestCount ?? 0)
      : 0,
    cloudflareCooldownUntilMs: Math.max(
      0,
      existing.cloudflareCooldownUntilMs ?? 0,
    ),
    geminiCooldownUntilMs: Math.max(0, existing.geminiCooldownUntilMs ?? 0),
    updatedAtMs: nowMs,
  };
}

function normalizeUserLimit(
  existing: UserRateLimitDoc | null,
  uid: string,
  nowMs: number,
): UserRateLimitDoc {
  const today = dayKeyUtc(nowMs);
  if (!existing) {
    return {
      uid,
      dayKey: today,
      asrJobsToday: 0,
      asrMinutesToday: 0,
      translateCallsToday: 0,
      lastAsrAtMs: 0,
      lastTranslateAtMs: 0,
      updatedAtMs: nowMs,
    };
  }

  const sameDay = existing.dayKey === today;
  return {
    uid,
    dayKey: today,
    asrJobsToday: sameDay ? Math.max(0, existing.asrJobsToday ?? 0) : 0,
    asrMinutesToday: sameDay ? Math.max(0, existing.asrMinutesToday ?? 0) : 0,
    translateCallsToday: sameDay
      ? Math.max(0, existing.translateCallsToday ?? 0)
      : 0,
    lastAsrAtMs: Math.max(0, existing.lastAsrAtMs ?? 0),
    lastTranslateAtMs: Math.max(0, existing.lastTranslateAtMs ?? 0),
    updatedAtMs: nowMs,
  };
}

function resolveOverrides(overrides?: GuardPolicyOverrides) {
  return {
    disabled: overrides?.disabled ?? process.env.BITZ_AI_DISABLED === "true",
    maxGlobalDailyAsrMinutes:
      overrides?.maxGlobalDailyAsrMinutes ??
      readEnvPositiveInt(
        "CAPBITZ_MAX_GLOBAL_DAILY_ASR_MINUTES",
        DEFAULT_MAX_GLOBAL_DAILY_ASR_MINUTES,
      ),
    maxGlobalDailyTranslates:
      overrides?.maxGlobalDailyTranslates ??
      readEnvPositiveInt(
        "CAPBITZ_MAX_GLOBAL_DAILY_TRANSLATES",
        DEFAULT_MAX_GLOBAL_DAILY_TRANSLATES,
      ),
    maxGlobalRpm:
      overrides?.maxGlobalRpm ??
      readEnvPositiveInt("CAPBITZ_MAX_GLOBAL_RPM", DEFAULT_MAX_GLOBAL_RPM),
    maxUserDailyAsrJobsFree:
      overrides?.maxUserDailyAsrJobsFree ?? DEFAULT_MAX_USER_DAILY_ASR_JOBS_FREE,
    maxUserDailyAsrJobsPro:
      overrides?.maxUserDailyAsrJobsPro ?? DEFAULT_MAX_USER_DAILY_ASR_JOBS_PRO,
    maxUserDailyAsrMinutesFree:
      overrides?.maxUserDailyAsrMinutesFree ??
      DEFAULT_MAX_USER_DAILY_ASR_MINUTES_FREE,
    maxUserDailyAsrMinutesPro:
      overrides?.maxUserDailyAsrMinutesPro ??
      DEFAULT_MAX_USER_DAILY_ASR_MINUTES_PRO,
    maxUserDailyTranslatesFree:
      overrides?.maxUserDailyTranslatesFree ??
      DEFAULT_MAX_USER_DAILY_TRANSLATES_FREE,
    maxUserDailyTranslatesPro:
      overrides?.maxUserDailyTranslatesPro ??
      DEFAULT_MAX_USER_DAILY_TRANSLATES_PRO,
  };
}

/**
 * Protects Cloudflare Workers AI and Gemini AI Studio quotas before reserving
 * tokens or dispatching external audio transcription requests.
 */
export async function preflightAsrGuardInStore(
  store: GuardStoreAdapter,
  params: {
    uid: string;
    durationMs: number;
    totalDurationMs?: number;
    chunkIndex?: number;
    hasCloudflare: boolean;
    hasGemini: boolean;
    nowMs?: number;
    policy?: GuardPolicyOverrides;
  },
): Promise<PreflightGuardResult> {
  const nowMs = params.nowMs ?? Date.now();
  const cfg = resolveOverrides(params.policy);

  if (cfg.disabled) {
    return {
      allowed: false,
      skipCloudflare: true,
      skipGemini: true,
      reason: "Bitz AI is temporarily paused for maintenance. Try again soon.",
    };
  }

  const chunkIndex = Math.max(0, Math.round(params.chunkIndex ?? 0));
  const isFollowUpChunk = chunkIndex > 0;
  const effectiveDurationMs = Math.max(
    params.durationMs,
    params.totalDurationMs ?? params.durationMs,
  );
  const jobMinutes = Math.max(1, Math.ceil(effectiveDurationMs / 60_000));

  return store.runTransaction(async (tx) => {
    const [rawBudget, rawUser, entitlement] = await Promise.all([
      tx.getGlobalBudget(),
      tx.getUserRateLimit(params.uid),
      tx.getUserEntitlement(params.uid),
    ]);

    const budget = normalizeGlobalBudget(rawBudget, nowMs);
    const userLimit = normalizeUserLimit(rawUser, params.uid, nowMs);

    const skipCloudflare =
      !params.hasCloudflare || budget.cloudflareCooldownUntilMs > nowMs;
    const skipGemini =
      !params.hasGemini || budget.geminiCooldownUntilMs > nowMs;

    if (skipCloudflare && skipGemini) {
      const cfLeft = Math.max(0, budget.cloudflareCooldownUntilMs - nowMs);
      const gmLeft = Math.max(0, budget.geminiCooldownUntilMs - nowMs);
      const minLeftMs = Math.min(
        params.hasCloudflare ? cfLeft || Infinity : Infinity,
        params.hasGemini ? gmLeft || Infinity : Infinity,
      );
      const retrySecs = Number.isFinite(minLeftMs)
        ? Math.max(15, Math.ceil(minLeftMs / 1000))
        : 60;
      return {
        allowed: false,
        skipCloudflare,
        skipGemini,
        retryAfterSeconds: retrySecs,
        reason:
          "Bitz AI servers are cooling down after peak traffic. Please retry in a few minutes.",
      };
    }

    if (budget.minuteRequestCount >= cfg.maxGlobalRpm) {
      return {
        allowed: false,
        skipCloudflare,
        skipGemini,
        retryAfterSeconds: 20,
        reason:
          "High traffic right now — please wait ~20 seconds and try again.",
      };
    }

    if (!isFollowUpChunk) {
      const sinceLastMs = nowMs - userLimit.lastAsrAtMs;
      if (userLimit.lastAsrAtMs > 0 && sinceLastMs < ASR_COOLDOWN_MS) {
        const waitSec = Math.max(
          1,
          Math.ceil((ASR_COOLDOWN_MS - sinceLastMs) / 1000),
        );
        return {
          allowed: false,
          skipCloudflare,
          skipGemini,
          retryAfterSeconds: waitSec,
          reason: `Please wait ${waitSec}s before starting another caption generation.`,
        };
      }

      if (budget.globalAsrMinutes + jobMinutes > cfg.maxGlobalDailyAsrMinutes) {
        return {
          allowed: false,
          skipCloudflare: true,
          skipGemini: true,
          reason:
            "Daily community Bitz AI processing limit reached. Service resets at 00:00 UTC.",
        };
      }

      const maxUserJobs = entitlement.isProActive
        ? cfg.maxUserDailyAsrJobsPro
        : cfg.maxUserDailyAsrJobsFree;
      const maxUserMinutes = entitlement.isProActive
        ? cfg.maxUserDailyAsrMinutesPro
        : cfg.maxUserDailyAsrMinutesFree;

      if (userLimit.asrJobsToday >= maxUserJobs) {
        return {
          allowed: false,
          skipCloudflare,
          skipGemini,
          reason: `Daily limit of ${maxUserJobs} caption generations reached for today.`,
        };
      }

      if (userLimit.asrMinutesToday + jobMinutes > maxUserMinutes) {
        return {
          allowed: false,
          skipCloudflare,
          skipGemini,
          reason: `Daily fair-use limit (${maxUserMinutes} mins/day) reached. Resets at 00:00 UTC.`,
        };
      }
    }

    await tx.setGlobalBudget({
      ...budget,
      minuteRequestCount: budget.minuteRequestCount + 1,
      globalAsrMinutes: isFollowUpChunk
        ? budget.globalAsrMinutes
        : budget.globalAsrMinutes + jobMinutes,
      updatedAtMs: nowMs,
    });

    await tx.setUserRateLimit(params.uid, {
      ...userLimit,
      asrJobsToday: isFollowUpChunk
        ? userLimit.asrJobsToday
        : userLimit.asrJobsToday + 1,
      asrMinutesToday: isFollowUpChunk
        ? userLimit.asrMinutesToday
        : userLimit.asrMinutesToday + jobMinutes,
      lastAsrAtMs: nowMs,
      updatedAtMs: nowMs,
    });

    return {
      allowed: true,
      skipCloudflare,
      skipGemini,
    };
  });
}

/**
 * Protects text-only Gemini Flash-Lite translation (`translateCaptions`) with
 * per-user cooldown, per-user daily caps, global RPM & daily ceiling, and the
 * Gemini quota circuit breaker.
 */
export async function preflightTranslateGuardInStore(
  store: GuardStoreAdapter,
  params: {
    uid: string;
    cueCount: number;
    totalChars: number;
    nowMs?: number;
    policy?: GuardPolicyOverrides;
  },
): Promise<PreflightGuardResult> {
  const nowMs = params.nowMs ?? Date.now();
  const cfg = resolveOverrides(params.policy);

  if (cfg.disabled) {
    return {
      allowed: false,
      skipCloudflare: true,
      skipGemini: true,
      reason: "Caption translation is paused for maintenance.",
    };
  }

  if (params.cueCount > MAX_TRANSLATE_CUES) {
    return {
      allowed: false,
      skipCloudflare: true,
      skipGemini: true,
      reason: `Too many cues in one translation request (max ${MAX_TRANSLATE_CUES}).`,
    };
  }
  if (params.totalChars > MAX_TRANSLATE_CHARS) {
    return {
      allowed: false,
      skipCloudflare: true,
      skipGemini: true,
      reason: "Transcript too long to translate in a single request.",
    };
  }

  return store.runTransaction(async (tx) => {
    const [rawBudget, rawUser, entitlement] = await Promise.all([
      tx.getGlobalBudget(),
      tx.getUserRateLimit(params.uid),
      tx.getUserEntitlement(params.uid),
    ]);

    const budget = normalizeGlobalBudget(rawBudget, nowMs);
    const userLimit = normalizeUserLimit(rawUser, params.uid, nowMs);

    if (budget.geminiCooldownUntilMs > nowMs) {
      const waitSec = Math.max(
        15,
        Math.ceil((budget.geminiCooldownUntilMs - nowMs) / 1000),
      );
      return {
        allowed: false,
        skipCloudflare: true,
        skipGemini: true,
        retryAfterSeconds: waitSec,
        reason:
          "Translation service is cooling down after peak demand. Please try again in a few minutes.",
      };
    }

    if (budget.minuteRequestCount >= cfg.maxGlobalRpm) {
      return {
        allowed: false,
        skipCloudflare: true,
        skipGemini: true,
        retryAfterSeconds: 20,
        reason:
          "High translation traffic right now — please wait ~20 seconds and retry.",
      };
    }

    const sinceLastMs = nowMs - userLimit.lastTranslateAtMs;
    if (
      userLimit.lastTranslateAtMs > 0 &&
      sinceLastMs < TRANSLATE_COOLDOWN_MS
    ) {
      const waitSec = Math.max(
        1,
        Math.ceil((TRANSLATE_COOLDOWN_MS - sinceLastMs) / 1000),
      );
      return {
        allowed: false,
        skipCloudflare: true,
        skipGemini: true,
        retryAfterSeconds: waitSec,
        reason: `Please wait ${waitSec}s before translating again.`,
      };
    }

    if (budget.globalTranslateCalls >= cfg.maxGlobalDailyTranslates) {
      return {
        allowed: false,
        skipCloudflare: true,
        skipGemini: true,
        reason:
          "Daily translation quota limit reached across servers. Resets at 00:00 UTC.",
      };
    }

    const maxDaily = entitlement.isProActive
      ? cfg.maxUserDailyTranslatesPro
      : cfg.maxUserDailyTranslatesFree;
    if (userLimit.translateCallsToday >= maxDaily) {
      return {
        allowed: false,
        skipCloudflare: true,
        skipGemini: true,
        reason: entitlement.isProActive
          ? `Daily Pro fair-use translation limit (${maxDaily}) reached.`
          : `Daily free limit of ${maxDaily} caption translations reached. Upgrade to Pro or try again tomorrow.`,
      };
    }

    await tx.setGlobalBudget({
      ...budget,
      minuteRequestCount: budget.minuteRequestCount + 1,
      globalTranslateCalls: budget.globalTranslateCalls + 1,
      updatedAtMs: nowMs,
    });

    await tx.setUserRateLimit(params.uid, {
      ...userLimit,
      translateCallsToday: userLimit.translateCallsToday + 1,
      lastTranslateAtMs: nowMs,
      updatedAtMs: nowMs,
    });

    return {
      allowed: true,
      skipCloudflare: true,
      skipGemini: false,
    };
  });
}

/**
 * Trips the shared Cloudflare or Gemini circuit breaker in Firestore when an
 * upstream API reports rate-limit / quota exhaustion so concurrent users stop
 * hammering the exhausted API.
 */
export async function recordProviderQuotaTripInStore(
  store: GuardStoreAdapter,
  params: {
    provider: "cloudflare" | "gemini";
    errorMessage: string;
    nowMs?: number;
  },
): Promise<void> {
  const nowMs = params.nowMs ?? Date.now();
  const lower = params.errorMessage.toLowerCase();

  let cooldownMs: number;
  if (params.provider === "cloudflare") {
    if (lower.includes("daily")) {
      // Wait up to next UTC day (or at least 1 hour) when daily neurons run dry.
      const nextUtcMidnight = Date.UTC(
        new Date(nowMs).getUTCFullYear(),
        new Date(nowMs).getUTCMonth(),
        new Date(nowMs).getUTCDate() + 1,
      );
      cooldownMs = Math.max(
        CLOUDFLARE_COOLDOWN_MS,
        Math.min(12 * 60 * 60 * 1000, nextUtcMidnight - nowMs),
      );
    } else {
      cooldownMs = CLOUDFLARE_COOLDOWN_MS;
    }
  } else {
    cooldownMs =
      lower.includes("daily") || lower.includes("rpd")
        ? GEMINI_DAILY_COOLDOWN_MS
        : GEMINI_RPM_COOLDOWN_MS;
  }

  await store.runTransaction(async (tx) => {
    const budget = normalizeGlobalBudget(await tx.getGlobalBudget(), nowMs);
    const targetUntil = nowMs + cooldownMs;
    await tx.setGlobalBudget({
      ...budget,
      cloudflareCooldownUntilMs:
        params.provider === "cloudflare"
          ? Math.max(budget.cloudflareCooldownUntilMs, targetUntil)
          : budget.cloudflareCooldownUntilMs,
      geminiCooldownUntilMs:
        params.provider === "gemini"
          ? Math.max(budget.geminiCooldownUntilMs, targetUntil)
          : budget.geminiCooldownUntilMs,
      updatedAtMs: nowMs,
    });
  });
}

/**
 * Releases fair-use job/minute accounting if token reservation was denied or
 * chunk 0 failed before producing captions, while preserving RPM cooldown counts.
 */
export async function rollbackAsrBudgetInStore(
  store: GuardStoreAdapter,
  params: {
    uid: string;
    durationMs: number;
    totalDurationMs?: number;
    chunkIndex?: number;
    nowMs?: number;
  },
): Promise<void> {
  const chunkIndex = Math.max(0, Math.round(params.chunkIndex ?? 0));
  if (chunkIndex > 0) return;

  const nowMs = params.nowMs ?? Date.now();
  const effectiveDurationMs = Math.max(
    params.durationMs,
    params.totalDurationMs ?? params.durationMs,
  );
  const jobMinutes = Math.max(1, Math.ceil(effectiveDurationMs / 60_000));

  await store.runTransaction(async (tx) => {
    const [rawBudget, rawUser] = await Promise.all([
      tx.getGlobalBudget(),
      tx.getUserRateLimit(params.uid),
    ]);
    if (rawBudget && rawBudget.dayKey === dayKeyUtc(nowMs)) {
      await tx.setGlobalBudget({
        ...rawBudget,
        globalAsrMinutes: Math.max(0, rawBudget.globalAsrMinutes - jobMinutes),
        updatedAtMs: nowMs,
      });
    }
    if (rawUser && rawUser.dayKey === dayKeyUtc(nowMs)) {
      await tx.setUserRateLimit(params.uid, {
        ...rawUser,
        asrJobsToday: Math.max(0, rawUser.asrJobsToday - 1),
        asrMinutesToday: Math.max(0, rawUser.asrMinutesToday - jobMinutes),
        updatedAtMs: nowMs,
      });
    }
  });
}
