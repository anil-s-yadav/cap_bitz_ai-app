import { createHash } from "node:crypto";
import { Firestore } from "firebase-admin/firestore";

export const STARTER_FREE_TOKENS = 20;
export const DAILY_FREE_DEPOSIT = 10;
export const WATCH_AD_REWARD_TOKENS = 5;
export const MAX_DAILY_REWARDED_ADS = 10;

export const PRODUCT_IDS = {
  tokens100: "capbitz_tokens_100",
  proMonthly: "capbitz_pro_monthly",
  proYearly: "capbitz_pro_yearly",
} as const;

export interface BillingProductMeta {
  kind: "tokens" | "pro";
  tokens?: number;
  durationDays?: number;
  priceInr: number;
  label: string;
}

export const PRODUCT_CATALOG: Record<string, BillingProductMeta> = {
  [PRODUCT_IDS.tokens100]: {
    kind: "tokens",
    tokens: 100,
    priceInr: 99,
    label: "100 Tokens Pack",
  },
  [PRODUCT_IDS.proMonthly]: {
    kind: "pro",
    durationDays: 32,
    priceInr: 199,
    label: "CapBitz Pro Monthly",
  },
  [PRODUCT_IDS.proYearly]: {
    kind: "pro",
    durationDays: 367,
    priceInr: 1199,
    label: "CapBitz Pro Yearly",
  },
};

export interface WalletDoc {
  uid: string;
  email: string;
  credits: number;
  dailyDepositAmount: number;
  lastDailyDepositDate: string;
  adsWatchedToday: number;
  lastAdDate: string;
  isProSubscribed: boolean;
  proPlanId: string | null;
  proExpiresAtMs: number | null;
  createdAtMs: number;
  updatedAtMs: number;
}

export interface WalletSnapshot {
  credits: number;
  dailyDepositAmount: number;
  dailyDepositClaimedToday: boolean;
  isProSubscribed: boolean;
  proPlanId: string | null;
  proExpiresAtMs: number | null;
  adsWatchedToday: number;
  maxDailyAds: number;
  starterGranted: boolean;
  dailyCreditedToday: boolean;
}

export interface WalletTransactionRecord {
  type:
    | "starter"
    | "daily_free"
    | "ad_reward"
    | "transcribe_spend"
    | "transcribe_refund"
    | "iap_tokens"
    | "iap_pro";
  amount: number;
  description: string;
  productId?: string;
  jobTotalChunks?: number;
  totalDurationMs?: number;
  expiresAtMs?: number;
  usedChunkIndices?: number[];
  createdAtMs: number;
}

export interface WalletTransactionContext {
  getUserDoc(uid: string): Promise<WalletDoc | null>;
  setUserDoc(uid: string, doc: WalletDoc): Promise<void>;
  hasTransaction(uid: string, txnId: string): Promise<boolean>;
  getTransaction(
    uid: string,
    txnId: string,
  ): Promise<WalletTransactionRecord | null>;
  putTransaction(
    uid: string,
    txnId: string,
    record: WalletTransactionRecord,
  ): Promise<void>;
}

export interface WalletStoreAdapter {
  runTransaction<T>(
    fn: (tx: WalletTransactionContext) => Promise<T>,
  ): Promise<T>;
}

export class FirestoreWalletStore implements WalletStoreAdapter {
  constructor(private readonly db: Firestore) {}

  runTransaction<T>(
    fn: (tx: WalletTransactionContext) => Promise<T>,
  ): Promise<T> {
    return this.db.runTransaction(async (tx) => {
      const ctx: WalletTransactionContext = {
        getUserDoc: async (uid) => {
          const snap = await tx.get(this.db.collection("users").doc(uid));
          if (!snap.exists) return null;
          return snap.data() as WalletDoc;
        },
        setUserDoc: async (uid, doc) => {
          tx.set(this.db.collection("users").doc(uid), doc, { merge: false });
        },
        hasTransaction: async (uid, txnId) => {
          const snap = await tx.get(
            this.db
              .collection("users")
              .doc(uid)
              .collection("transactions")
              .doc(txnId),
          );
          return snap.exists;
        },
        getTransaction: async (uid, txnId) => {
          const snap = await tx.get(
            this.db
              .collection("users")
              .doc(uid)
              .collection("transactions")
              .doc(txnId),
          );
          if (!snap.exists) return null;
          return snap.data() as WalletTransactionRecord;
        },
        putTransaction: async (uid, txnId, record) => {
          tx.set(
            this.db
              .collection("users")
              .doc(uid)
              .collection("transactions")
              .doc(txnId),
            record,
          );
        },
      };
      return fn(ctx);
    });
  }
}

export function tokensForDurationMs(durationMs: number): number {
  const safeMs = Number.isFinite(durationMs) && durationMs > 0 ? durationMs : 0;
  if (safeMs < 10 * 60 * 1000) return 5;
  if (safeMs <= 30 * 60 * 1000) return 10;
  if (safeMs <= 60 * 60 * 1000) return 20;
  return 35;
}

export function getServerDayKey(nowMs: number): string {
  // Server UTC date ensures consistent tamper-proof daily reset.
  return new Date(nowMs).toISOString().slice(0, 10);
}

function normalizeWalletForDay(
  existing: WalletDoc | null,
  params: { uid: string; email: string; nowMs: number },
): {
  doc: WalletDoc;
  starterGranted: boolean;
  dailyCreditedToday: boolean;
} {
  const todayKey = getServerDayKey(params.nowMs);

  if (!existing) {
    return {
      doc: {
        uid: params.uid,
        email: params.email,
        credits: STARTER_FREE_TOKENS,
        dailyDepositAmount: DAILY_FREE_DEPOSIT,
        lastDailyDepositDate: todayKey,
        adsWatchedToday: 0,
        lastAdDate: todayKey,
        isProSubscribed: false,
        proPlanId: null,
        proExpiresAtMs: null,
        createdAtMs: params.nowMs,
        updatedAtMs: params.nowMs,
      },
      starterGranted: true,
      dailyCreditedToday: false,
    };
  }

  let credits = Math.max(0, Math.round(existing.credits ?? 0));
  let isPro = Boolean(existing.isProSubscribed);
  let proPlanId = existing.proPlanId ?? null;
  let proExpiresAtMs = existing.proExpiresAtMs ?? null;

  if (isPro && proExpiresAtMs != null && proExpiresAtMs < params.nowMs) {
    isPro = false;
    proPlanId = null;
    proExpiresAtMs = null;
  }

  let lastDailyDepositDate = existing.lastDailyDepositDate || todayKey;
  let dailyCreditedToday = false;

  if (isPro) {
    lastDailyDepositDate = todayKey;
  } else if (lastDailyDepositDate !== todayKey) {
    credits += DAILY_FREE_DEPOSIT;
    lastDailyDepositDate = todayKey;
    dailyCreditedToday = true;
  }

  const sameAdDay = existing.lastAdDate === todayKey;
  const adsWatchedToday = sameAdDay
    ? Math.max(0, Math.round(existing.adsWatchedToday ?? 0))
    : 0;

  return {
    doc: {
      uid: params.uid,
      email: params.email || existing.email || "",
      credits,
      dailyDepositAmount: DAILY_FREE_DEPOSIT,
      lastDailyDepositDate,
      adsWatchedToday,
      lastAdDate: todayKey,
      isProSubscribed: isPro,
      proPlanId,
      proExpiresAtMs,
      createdAtMs: existing.createdAtMs || params.nowMs,
      updatedAtMs: params.nowMs,
    },
    starterGranted: false,
    dailyCreditedToday,
  };
}

function toSnapshot(
  doc: WalletDoc,
  flags: { starterGranted: boolean; dailyCreditedToday: boolean },
): WalletSnapshot {
  return {
    credits: doc.credits,
    dailyDepositAmount: doc.dailyDepositAmount,
    dailyDepositClaimedToday: true,
    isProSubscribed: doc.isProSubscribed,
    proPlanId: doc.proPlanId,
    proExpiresAtMs: doc.proExpiresAtMs,
    adsWatchedToday: doc.adsWatchedToday,
    maxDailyAds: MAX_DAILY_REWARDED_ADS,
    starterGranted: flags.starterGranted,
    dailyCreditedToday: flags.dailyCreditedToday,
  };
}

export async function syncUserWalletInStore(
  store: WalletStoreAdapter,
  params: { uid: string; email: string; nowMs?: number },
): Promise<WalletSnapshot> {
  const nowMs = params.nowMs ?? Date.now();
  const todayKey = getServerDayKey(nowMs);

  return store.runTransaction(async (tx) => {
    const existing = await tx.getUserDoc(params.uid);
    const { doc, starterGranted, dailyCreditedToday } = normalizeWalletForDay(
      existing,
      { uid: params.uid, email: params.email, nowMs },
    );

    if (
      !existing ||
      starterGranted ||
      dailyCreditedToday ||
      existing.lastAdDate !== todayKey ||
      existing.isProSubscribed !== doc.isProSubscribed
    ) {
      await tx.setUserDoc(params.uid, doc);
    }

    if (starterGranted) {
      await tx.putTransaction(params.uid, `starter_${params.uid}`, {
        type: "starter",
        amount: STARTER_FREE_TOKENS,
        description: "Starter welcome tokens",
        createdAtMs: nowMs,
      });
    } else if (dailyCreditedToday) {
      await tx.putTransaction(params.uid, `daily_${todayKey}`, {
        type: "daily_free",
        amount: DAILY_FREE_DEPOSIT,
        description: `Daily free token deposit (${todayKey})`,
        createdAtMs: nowMs,
      });
    }

    return toSnapshot(doc, { starterGranted, dailyCreditedToday });
  });
}

export interface ReserveTokensResult {
  allowed: boolean;
  chargedTokens: number;
  refundableTokens: number;
  remainingCredits: number;
  isProSubscribed: boolean;
  reservationTxnId: string | null;
  denyReason?: string;
}

const MULTI_CHUNK_JOB_TTL_MS = 30 * 60 * 1000;
const MAX_CHUNKS_PER_JOB = 24;

export async function reserveTranscriptionTokensInStore(
  store: WalletStoreAdapter,
  params: {
    uid: string;
    email: string;
    durationMs: number;
    requestId?: string;
    jobId?: string;
    chunkIndex?: number;
    totalChunks?: number;
    totalDurationMs?: number;
    nowMs?: number;
  },
): Promise<ReserveTokensResult> {
  const nowMs = params.nowMs ?? Date.now();
  const safeTotalChunks =
    typeof params.totalChunks === "number" && Number.isFinite(params.totalChunks)
      ? Math.max(1, Math.min(MAX_CHUNKS_PER_JOB, Math.round(params.totalChunks)))
      : 1;
  const safeChunkIndex =
    typeof params.chunkIndex === "number" && Number.isFinite(params.chunkIndex)
      ? Math.max(0, Math.round(params.chunkIndex))
      : 0;
  const cleanJobId = (params.jobId ?? "").trim();
  const isMultiChunk = cleanJobId.length > 0 && safeTotalChunks > 1;
  const effectiveDurationMs = isMultiChunk
    ? Math.max(params.durationMs, params.totalDurationMs ?? params.durationMs)
    : params.durationMs;
  const cost = tokensForDurationMs(effectiveDurationMs);

  return store.runTransaction(async (tx) => {
    const existing = await tx.getUserDoc(params.uid);
    const { doc, starterGranted, dailyCreditedToday } = normalizeWalletForDay(
      existing,
      { uid: params.uid, email: params.email, nowMs },
    );

    if (starterGranted) {
      await tx.putTransaction(params.uid, `starter_${params.uid}`, {
        type: "starter",
        amount: STARTER_FREE_TOKENS,
        description: "Starter welcome tokens",
        createdAtMs: nowMs,
      });
    } else if (dailyCreditedToday) {
      await tx.putTransaction(
        params.uid,
        `daily_${doc.lastDailyDepositDate}`,
        {
          type: "daily_free",
          amount: DAILY_FREE_DEPOSIT,
          description: `Daily free token deposit (${doc.lastDailyDepositDate})`,
          createdAtMs: nowMs,
        },
      );
    }

    if (isMultiChunk) {
      if (safeChunkIndex >= safeTotalChunks) {
        return {
          allowed: false,
          chargedTokens: 0,
          refundableTokens: 0,
          remainingCredits: doc.credits,
          isProSubscribed: doc.isProSubscribed,
          reservationTxnId: null,
          denyReason: "Invalid audio chunk index.",
        };
      }

      const parentTxnId = `job_${hashId(cleanJobId)}`;
      if (safeChunkIndex > 0) {
        const parent = await tx.getTransaction(params.uid, parentTxnId);
        const alreadyRefunded = await tx.hasTransaction(
          params.uid,
          `refund_${parentTxnId}`,
        );
        const usedIndices = parent?.usedChunkIndices ?? [];
        const isExpired = nowMs > (parent?.expiresAtMs ?? 0);
        if (
          !parent ||
          parent.type !== "transcribe_spend" ||
          parent.jobTotalChunks !== safeTotalChunks ||
          isExpired ||
          alreadyRefunded ||
          usedIndices.includes(safeChunkIndex)
        ) {
          return {
            allowed: false,
            chargedTokens: 0,
            refundableTokens: 0,
            remainingCredits: doc.credits,
            isProSubscribed: doc.isProSubscribed,
            reservationTxnId: null,
            denyReason:
              "Multi-chunk transcription session expired or already used. Please restart caption generation.",
          };
        }

        await tx.putTransaction(params.uid, parentTxnId, {
          ...parent,
          usedChunkIndices: [...usedIndices, safeChunkIndex],
        });
        if (!existing || starterGranted || dailyCreditedToday) {
          await tx.setUserDoc(params.uid, doc);
        }

        return {
          allowed: true,
          chargedTokens: 0,
          refundableTokens: Math.max(0, -(parent.amount ?? 0)),
          remainingCredits: doc.credits,
          isProSubscribed: doc.isProSubscribed,
          reservationTxnId: parentTxnId,
        };
      }

      // chunkIndex === 0 of multi-chunk job: ensure jobId is unused.
      const priorJob = await tx.getTransaction(params.uid, parentTxnId);
      if (priorJob) {
        return {
          allowed: false,
          chargedTokens: 0,
          refundableTokens: 0,
          remainingCredits: doc.credits,
          isProSubscribed: doc.isProSubscribed,
          reservationTxnId: null,
          denyReason:
            "Transcription job already initialized. Please restart generation.",
        };
      }

      if (doc.isProSubscribed) {
        await tx.setUserDoc(params.uid, { ...doc, updatedAtMs: nowMs });
        await tx.putTransaction(params.uid, parentTxnId, {
          type: "transcribe_spend",
          amount: 0,
          description: `Bitz AI Pro (${safeTotalChunks} chunks, ${Math.round(effectiveDurationMs / 1000)}s)`,
          jobTotalChunks: safeTotalChunks,
          totalDurationMs: effectiveDurationMs,
          expiresAtMs: nowMs + MULTI_CHUNK_JOB_TTL_MS,
          usedChunkIndices: [0],
          createdAtMs: nowMs,
        });
        return {
          allowed: true,
          chargedTokens: 0,
          refundableTokens: 0,
          remainingCredits: doc.credits,
          isProSubscribed: true,
          reservationTxnId: parentTxnId,
        };
      }

      if (doc.credits < cost) {
        if (!existing || starterGranted || dailyCreditedToday) {
          await tx.setUserDoc(params.uid, doc);
        }
        return {
          allowed: false,
          chargedTokens: 0,
          refundableTokens: 0,
          remainingCredits: doc.credits,
          isProSubscribed: false,
          reservationTxnId: null,
        };
      }

      const updatedCredits = doc.credits - cost;
      await tx.setUserDoc(params.uid, {
        ...doc,
        credits: updatedCredits,
        updatedAtMs: nowMs,
      });
      await tx.putTransaction(params.uid, parentTxnId, {
        type: "transcribe_spend",
        amount: -cost,
        description: `Bitz AI transcription (${Math.round(effectiveDurationMs / 1000)}s • ${safeTotalChunks} chunks)`,
        jobTotalChunks: safeTotalChunks,
        totalDurationMs: effectiveDurationMs,
        expiresAtMs: nowMs + MULTI_CHUNK_JOB_TTL_MS,
        usedChunkIndices: [0],
        createdAtMs: nowMs,
      });
      return {
        allowed: true,
        chargedTokens: cost,
        refundableTokens: cost,
        remainingCredits: updatedCredits,
        isProSubscribed: false,
        reservationTxnId: parentTxnId,
      };
    }

    if (doc.isProSubscribed) {
      if (!existing || starterGranted || dailyCreditedToday) {
        await tx.setUserDoc(params.uid, doc);
      }
      return {
        allowed: true,
        chargedTokens: 0,
        refundableTokens: 0,
        remainingCredits: doc.credits,
        isProSubscribed: true,
        reservationTxnId: null,
      };
    }

    if (doc.credits < cost) {
      if (!existing || starterGranted || dailyCreditedToday) {
        await tx.setUserDoc(params.uid, doc);
      }
      return {
        allowed: false,
        chargedTokens: 0,
        refundableTokens: 0,
        remainingCredits: doc.credits,
        isProSubscribed: false,
        reservationTxnId: null,
      };
    }

    const updatedCredits = doc.credits - cost;
    const txnId = `spend_${nowMs}_${Math.random().toString(36).slice(2, 8)}`;
    await tx.setUserDoc(params.uid, {
      ...doc,
      credits: updatedCredits,
      updatedAtMs: nowMs,
    });
    await tx.putTransaction(params.uid, txnId, {
      type: "transcribe_spend",
      amount: -cost,
      description: `Bitz AI transcription (${Math.round(params.durationMs / 1000)}s)${params.requestId ? ` [${params.requestId}]` : ""}`,
      createdAtMs: nowMs,
    });

    return {
      allowed: true,
      chargedTokens: cost,
      refundableTokens: cost,
      remainingCredits: updatedCredits,
      isProSubscribed: false,
      reservationTxnId: txnId,
    };
  });
}

export async function refundTranscriptionTokensInStore(
  store: WalletStoreAdapter,
  params: {
    uid: string;
    chargedTokens: number;
    reservationTxnId: string | null;
    reason: string;
    nowMs?: number;
  },
): Promise<number> {
  if (params.chargedTokens <= 0) return 0;
  const nowMs = params.nowMs ?? Date.now();

  return store.runTransaction(async (tx) => {
    const existing = await tx.getUserDoc(params.uid);
    if (!existing) return 0;
    const refundTxnId = params.reservationTxnId
      ? `refund_${params.reservationTxnId}`
      : `refund_${nowMs}`;
    if (await tx.hasTransaction(params.uid, refundTxnId)) {
      return existing.credits;
    }

    const updatedCredits = Math.max(0, existing.credits + params.chargedTokens);
    await tx.setUserDoc(params.uid, {
      ...existing,
      credits: updatedCredits,
      updatedAtMs: nowMs,
    });
    await tx.putTransaction(params.uid, refundTxnId, {
      type: "transcribe_refund",
      amount: params.chargedTokens,
      description: `Auto-refund after ASR error: ${params.reason}`.slice(
        0,
        160,
      ),
      createdAtMs: nowMs,
    });
    return updatedCredits;
  });
}

export interface GrantAdRewardResult {
  granted: boolean;
  rewardTokens: number;
  snapshot: WalletSnapshot;
  reason?: string;
}

export async function grantAdRewardInStore(
  store: WalletStoreAdapter,
  params: {
    uid: string;
    email: string;
    rewardSessionId?: string;
    nowMs?: number;
  },
): Promise<GrantAdRewardResult> {
  const nowMs = params.nowMs ?? Date.now();

  return store.runTransaction(async (tx) => {
    const existing = await tx.getUserDoc(params.uid);
    const { doc, starterGranted, dailyCreditedToday } = normalizeWalletForDay(
      existing,
      { uid: params.uid, email: params.email, nowMs },
    );

    if (params.rewardSessionId) {
      const replayTxnId = `ad_${hashId(params.rewardSessionId)}`;
      if (await tx.hasTransaction(params.uid, replayTxnId)) {
        return {
          granted: false,
          rewardTokens: 0,
          snapshot: toSnapshot(doc, { starterGranted, dailyCreditedToday }),
          reason: "Reward already credited for this ad session.",
        };
      }
    }

    if (doc.adsWatchedToday >= MAX_DAILY_REWARDED_ADS) {
      await tx.setUserDoc(params.uid, doc);
      return {
        granted: false,
        rewardTokens: 0,
        snapshot: toSnapshot(doc, { starterGranted, dailyCreditedToday }),
        reason: `Daily limit of ${MAX_DAILY_REWARDED_ADS} rewarded ads reached. Come back tomorrow or upgrade to Pro.`,
      };
    }

    const updatedDoc: WalletDoc = {
      ...doc,
      credits: doc.credits + WATCH_AD_REWARD_TOKENS,
      adsWatchedToday: doc.adsWatchedToday + 1,
      updatedAtMs: nowMs,
    };

    await tx.setUserDoc(params.uid, updatedDoc);
    const txnId = params.rewardSessionId
      ? `ad_${hashId(params.rewardSessionId)}`
      : `ad_${nowMs}_${Math.random().toString(36).slice(2, 8)}`;
    await tx.putTransaction(params.uid, txnId, {
      type: "ad_reward",
      amount: WATCH_AD_REWARD_TOKENS,
      description: "Rewarded video ad token bonus",
      createdAtMs: nowMs,
    });

    return {
      granted: true,
      rewardTokens: WATCH_AD_REWARD_TOKENS,
      snapshot: toSnapshot(updatedDoc, { starterGranted, dailyCreditedToday }),
    };
  });
}

export interface ApplyPurchaseResult {
  applied: boolean;
  duplicate: boolean;
  snapshot: WalletSnapshot;
}

export async function applyPlayPurchaseInStore(
  store: WalletStoreAdapter,
  params: {
    uid: string;
    email: string;
    productId: string;
    purchaseToken: string;
    nowMs?: number;
  },
): Promise<ApplyPurchaseResult> {
  const product = PRODUCT_CATALOG[params.productId];
  if (!product) {
    throw new Error(`Unsupported product ID: ${params.productId}`);
  }
  const token = params.purchaseToken.trim();
  if (!token) {
    throw new Error("Missing Play Billing purchase token.");
  }

  const nowMs = params.nowMs ?? Date.now();
  const txnId = `iap_${hashId(`${params.productId}:${token}`)}`;

  return store.runTransaction(async (tx) => {
    const existing = await tx.getUserDoc(params.uid);
    const { doc, starterGranted, dailyCreditedToday } = normalizeWalletForDay(
      existing,
      { uid: params.uid, email: params.email, nowMs },
    );

    if (await tx.hasTransaction(params.uid, txnId)) {
      return {
        applied: false,
        duplicate: true,
        snapshot: toSnapshot(doc, { starterGranted, dailyCreditedToday }),
      };
    }

    let updatedDoc: WalletDoc = { ...doc, updatedAtMs: nowMs };
    if (product.kind === "tokens") {
      const bonus = product.tokens ?? 0;
      updatedDoc = {
        ...updatedDoc,
        credits: updatedDoc.credits + bonus,
      };
      await tx.putTransaction(params.uid, txnId, {
        type: "iap_tokens",
        amount: bonus,
        description: product.label,
        productId: params.productId,
        createdAtMs: nowMs,
      });
    } else {
      const durationMs = (product.durationDays ?? 32) * 24 * 60 * 60 * 1000;
      const baseMs = Math.max(nowMs, updatedDoc.proExpiresAtMs ?? nowMs);
      updatedDoc = {
        ...updatedDoc,
        isProSubscribed: true,
        proPlanId: params.productId,
        proExpiresAtMs: baseMs + durationMs,
      };
      await tx.putTransaction(params.uid, txnId, {
        type: "iap_pro",
        amount: 0,
        description: product.label,
        productId: params.productId,
        createdAtMs: nowMs,
      });
    }

    await tx.setUserDoc(params.uid, updatedDoc);
    return {
      applied: true,
      duplicate: false,
      snapshot: toSnapshot(updatedDoc, { starterGranted, dailyCreditedToday }),
    };
  });
}

function hashId(input: string): string {
  return createHash("sha256").update(input).digest("hex").slice(0, 32);
}
