export interface TimedWord {
  word: string;
  startMs: number;
  endMs: number;
}

export interface TranscriptionResult {
  transcript: string;
  words: TimedWord[];
  detectedLanguage: string;
  modelPipeline: string;
}

export interface FreeTierTranscriptionParams {
  cloudflareAccountId?: string;
  cloudflareApiToken?: string;
  geminiApiKey?: string;
  audioBase64: string;
  mimeType: string;
  languageCode: string;
  durationMs: number;
}

const GEMINI_INTERACTIONS_URL =
  "https://generativelanguage.googleapis.com/v1beta/interactions";
const CLOUDFLARE_WHISPER_MODEL = "@cf/openai/whisper-large-v3-turbo";

const BCP47_MAP: Record<string, string[]> = {
  auto: [],
  hinglish: ["hi-IN", "en-IN"],
  hi: ["hi-IN"],
  en: ["en-IN", "en-US"],
  mr: ["mr-IN"],
  ta: ["ta-IN"],
  te: ["te-IN"],
  bn: ["bn-IN"],
  gu: ["gu-IN"],
  kn: ["kn-IN"],
  ml: ["ml-IN"],
  pa: ["pa-IN"],
  as: ["as-IN"],
  or: ["or-IN"],
  ne: ["ne-NP"],
  af: ["af-ZA"],
  am: ["am-ET"],
  ar: ["ar-EG"],
  hy: ["hy-AM"],
  az: ["az-AZ"],
  be: ["be-BY"],
  bs: ["bs-BA"],
  bg: ["bg-BG"],
  my: ["my-MM"],
  ca: ["ca-ES"],
  km: ["km-KH"],
  hr: ["hr-HR"],
  cs: ["cs-CZ"],
  da: ["da-DK"],
  nl: ["nl-NL"],
  et: ["et-EE"],
  fa: ["fa-IR"],
  tl: ["fil-PH"],
  fi: ["fi-FI"],
  fr: ["fr-FR"],
  gl: ["gl-ES"],
  ka: ["ka-GE"],
  de: ["de-DE"],
  el: ["el-GR"],
  ha: ["ha-NG"],
  he: ["he-IL"],
  hu: ["hu-HU"],
  is: ["is-IS"],
  id: ["id-ID"],
  it: ["it-IT"],
  ja: ["ja-JP"],
  jv: ["jv-ID"],
  kk: ["kk-KZ"],
  ko: ["ko-KR"],
  ky: ["ky-KG"],
  lv: ["lv-LV"],
  lt: ["lt-LT"],
  mk: ["mk-MK"],
  ms: ["ms-MY"],
  mt: ["mt-MT"],
  mn: ["mn-MN"],
  no: ["nb-NO"],
  pl: ["pl-PL"],
  pt: ["pt-BR", "pt-PT"],
  ro: ["ro-RO"],
  ru: ["ru-RU"],
  sr: ["sr-RS"],
  sk: ["sk-SK"],
  sl: ["sl-SI"],
  es: ["es-US", "es-419"],
  sw: ["sw-KE"],
  sv: ["sv-SE"],
  tg: ["tg-TJ"],
  th: ["th-TH"],
  tr: ["tr-TR"],
  uk: ["uk-UA"],
  uz: ["uz-UZ"],
  vi: ["vi-VN"],
  zh: ["cmn-Hans-CN"],
};

export function toGeminiBcp47Codes(languageCode: string): string[] {
  const key = languageCode.trim().toLowerCase();
  return BCP47_MAP[key] ?? [];
}

export function toWhisperLanguageCode(languageCode: string): string | undefined {
  const key = languageCode.trim().toLowerCase();
  if (!key || key === "auto") return undefined;
  if (key === "hinglish") return "hi";
  const base = key.split(/[-_]/)[0];
  return base.length >= 2 && base.length <= 3 ? base : undefined;
}

function buildWhisperInitialPrompt(languageCode: string): string | undefined {
  const key = languageCode.trim().toLowerCase();
  if (key === "hinglish") {
    return "Namaste dosto, welcome back! Aaj ke video mein dekhte hain step by step.";
  }
  if (key === "hi") {
    return "नमस्ते दोस्तों, आज के वीडियो में आपका स्वागत है।";
  }
  if (key === "en") {
    return "Welcome to today's video! Let's jump right into it.";
  }
  return undefined;
}

function parseOffsetToMs(offset: unknown): number | null {
  if (typeof offset === "number" && Number.isFinite(offset)) {
    return Math.max(0, Math.round(offset * 1000));
  }
  if (typeof offset === "string") {
    const cleaned = offset.trim().replace(/s$/i, "");
    const secs = Number.parseFloat(cleaned);
    if (Number.isFinite(secs)) {
      return Math.max(0, Math.round(secs * 1000));
    }
  }
  return null;
}

export function normalizeTimedWords(
  words: TimedWord[],
  durationMs: number,
): TimedWord[] {
  let cursorMs = 0;
  const normalized: TimedWord[] = [];

  for (const item of words) {
    const cleanWord = item.word.trim();
    if (!cleanWord) continue;

    const rawStart = Number.isFinite(item.startMs) ? item.startMs : cursorMs;
    const rawEnd = Number.isFinite(item.endMs) ? item.endMs : rawStart + 220;

    const clampedEnd =
      durationMs > 0
        ? Math.min(Math.max(60, Math.round(rawEnd)), durationMs)
        : Math.max(60, Math.round(rawEnd));
    const maxAllowedStart = Math.max(0, clampedEnd - 60);
    const startMs = Math.min(
      Math.max(cursorMs, Math.round(rawStart)),
      maxAllowedStart,
    );
    const endMs = Math.max(startMs + 60, clampedEnd);

    normalized.push({ word: cleanWord, startMs, endMs });
    cursorMs = startMs;
  }
  return normalized;
}

export function distributeWordsAcrossSpan(
  text: string,
  spanStartMs: number,
  spanEndMs: number,
): TimedWord[] {
  const tokens = text
    .trim()
    .split(/\s+/)
    .filter((t) => t.length > 0);
  if (tokens.length === 0) return [];

  const safeStart = Math.max(0, Math.round(spanStartMs));
  const safeEnd = Math.max(safeStart + 60 * tokens.length, Math.round(spanEndMs));
  const totalDur = safeEnd - safeStart;
  const totalWeight = tokens.reduce(
    (sum, tok) => sum + Math.max(1, tok.length),
    0,
  );

  const out: TimedWord[] = [];
  let cursor = safeStart;
  for (let i = 0; i < tokens.length; i++) {
    const isLast = i === tokens.length - 1;
    const weight = Math.max(1, tokens[i].length);
    const wordDur = isLast
      ? Math.max(60, safeEnd - cursor)
      : Math.max(60, Math.round((totalDur * weight) / totalWeight));
    const wordEnd = isLast
      ? Math.max(cursor + 60, safeEnd)
      : Math.min(Math.max(cursor + 60, safeEnd), cursor + wordDur);

    out.push({ word: tokens[i], startMs: cursor, endMs: wordEnd });
    cursor = wordEnd;
  }
  return out;
}

function parseVttTimestampMs(stamp: string): number | null {
  const clean = stamp.trim().replace(",", ".");
  const parts = clean.split(":");
  if (parts.length < 2 || parts.length > 3) return null;

  let hours = 0;
  let minutes = 0;
  let seconds = 0;
  if (parts.length === 3) {
    hours = Number.parseInt(parts[0], 10);
    minutes = Number.parseInt(parts[1], 10);
    seconds = Number.parseFloat(parts[2]);
  } else {
    minutes = Number.parseInt(parts[0], 10);
    seconds = Number.parseFloat(parts[1]);
  }
  if (!Number.isFinite(hours) || !Number.isFinite(minutes) || !Number.isFinite(seconds)) {
    return null;
  }
  return Math.max(0, Math.round(((hours * 60 + minutes) * 60 + seconds) * 1000));
}

export function parseVttToTimedWords(vtt: string, durationMs: number): TimedWord[] {
  const lines = vtt.replace(/\r/g, "").split("\n");
  const rawWords: TimedWord[] = [];
  let currentStart: number | null = null;
  let currentEnd: number | null = null;
  let textLines: string[] = [];

  const flush = () => {
    if (currentStart !== null && currentEnd !== null && textLines.length > 0) {
      const joined = textLines.join(" ").replace(/<[^>]+>/g, " ").trim();
      if (joined) {
        rawWords.push(...distributeWordsAcrossSpan(joined, currentStart, currentEnd));
      }
    }
    currentStart = null;
    currentEnd = null;
    textLines = [];
  };

  for (const rawLine of lines) {
    const line = rawLine.trim();
    if (!line || line === "WEBVTT") {
      flush();
      continue;
    }
    if (line.includes("-->")) {
      flush();
      const [startPart, endPartRaw] = line.split("-->");
      const endPart = endPartRaw.trim().split(/\s+/)[0];
      currentStart = parseVttTimestampMs(startPart);
      currentEnd = parseVttTimestampMs(endPart);
      continue;
    }
    if (currentStart !== null) {
      textLines.push(line);
    }
  }
  flush();
  return normalizeTimedWords(rawWords, durationMs);
}

interface CloudflareRawWord {
  word?: string;
  text?: string;
  start?: number;
  end?: number;
}

interface CloudflareRawSegment {
  start?: number;
  end?: number;
  text?: string;
  words?: CloudflareRawWord[];
}

export interface CloudflareWhisperResponse {
  success?: boolean;
  errors?: Array<{ code?: number; message?: string }>;
  result?: {
    text?: string;
    vtt?: string;
    words?: CloudflareRawWord[];
    segments?: CloudflareRawSegment[];
    transcription_info?: {
      language?: string;
      duration?: number;
    };
  };
  // Workers direct binding compatibility if unwrapped:
  text?: string;
  vtt?: string;
  words?: CloudflareRawWord[];
  segments?: CloudflareRawSegment[];
}

export function extractCloudflareTimedWords(
  payload: CloudflareWhisperResponse,
  durationMs: number,
): { transcript: string; words: TimedWord[]; detectedLanguage?: string } {
  const result = payload.result ?? payload;
  const fullText = (result.text ?? "").trim();
  const detectedLanguage = payload.result?.transcription_info?.language;

  // 1) Prefer native word-level timestamps if present directly or inside segments.
  const explicitWords: TimedWord[] = [];
  if (Array.isArray(result.words)) {
    for (const w of result.words) {
      const token = (w.word ?? w.text ?? "").trim();
      if (!token) continue;
      const startMs = parseOffsetToMs(w.start) ?? 0;
      const endMs = parseOffsetToMs(w.end) ?? startMs + 220;
      explicitWords.push({ word: token, startMs, endMs });
    }
  }
  if (explicitWords.length === 0 && Array.isArray(result.segments)) {
    for (const seg of result.segments) {
      if (Array.isArray(seg.words) && seg.words.length > 0) {
        for (const w of seg.words) {
          const token = (w.word ?? w.text ?? "").trim();
          if (!token) continue;
          const startMs = parseOffsetToMs(w.start) ?? 0;
          const endMs = parseOffsetToMs(w.end) ?? startMs + 220;
          explicitWords.push({ word: token, startMs, endMs });
        }
      }
    }
  }
  if (explicitWords.length > 0) {
    const normalized = normalizeTimedWords(explicitWords, durationMs);
    return {
      transcript: fullText || normalized.map((w) => w.word).join(" "),
      words: normalized,
      detectedLanguage,
    };
  }

  // 2) Distribute words proportionally across Whisper's tight phrase segments.
  if (Array.isArray(result.segments) && result.segments.length > 0) {
    const segWords: TimedWord[] = [];
    for (const seg of result.segments) {
      const segText = (seg.text ?? "").trim();
      if (!segText) continue;
      const sMs = parseOffsetToMs(seg.start) ?? 0;
      const eMs = parseOffsetToMs(seg.end) ?? sMs + 1200;
      segWords.push(...distributeWordsAcrossSpan(segText, sMs, eMs));
    }
    if (segWords.length > 0) {
      const normalized = normalizeTimedWords(segWords, durationMs);
      return {
        transcript: fullText || normalized.map((w) => w.word).join(" "),
        words: normalized,
        detectedLanguage,
      };
    }
  }

  // 3) Fall back to WebVTT cues if returned without JSON segments.
  if (typeof result.vtt === "string" && result.vtt.trim()) {
    const vttWords = parseVttToTimedWords(result.vtt, durationMs);
    if (vttWords.length > 0) {
      return {
        transcript: fullText || vttWords.map((w) => w.word).join(" "),
        words: vttWords,
        detectedLanguage,
      };
    }
  }

  // 4) Last resort: single-span proportional text distribution.
  if (fullText) {
    const spanWords = normalizeTimedWords(
      distributeWordsAcrossSpan(fullText, 0, Math.max(1000, durationMs)),
      durationMs,
    );
    return {
      transcript: fullText,
      words: spanWords,
      detectedLanguage,
    };
  }

  return { transcript: "", words: [], detectedLanguage };
}

interface RawWordAnnotation {
  type?: string;
  text?: string;
  word?: string;
  start_offset?: string | number;
  end_offset?: string | number;
  startOffset?: string | number;
  endOffset?: string | number;
}

interface InteractionResponseShape {
  output_text?: string;
  outputText?: string;
  outputs?: Array<{ text?: string }>;
  steps?: Array<{
    content?: Array<{
      type?: string;
      text?: string;
      annotations?: RawWordAnnotation[];
    }>;
  }>;
}

function extractResponseText(data: InteractionResponseShape): string {
  if (typeof data.output_text === "string" && data.output_text.trim()) {
    return data.output_text.trim();
  }
  if (typeof data.outputText === "string" && data.outputText.trim()) {
    return data.outputText.trim();
  }
  const parts: string[] = [];
  for (const step of data.steps ?? []) {
    for (const content of step.content ?? []) {
      if (typeof content.text === "string" && content.text.trim()) {
        parts.push(content.text.trim());
      }
    }
  }
  if (parts.length > 0) return parts.join(" ");
  const lastOut = data.outputs?.[data.outputs.length - 1]?.text;
  return typeof lastOut === "string" ? lastOut.trim() : "";
}

function extractGeminiTimedWords(
  data: InteractionResponseShape,
  durationMs: number,
): TimedWord[] {
  const out: TimedWord[] = [];
  let cursorMs = 0;

  for (const step of data.steps ?? []) {
    for (const content of step.content ?? []) {
      for (const ann of content.annotations ?? []) {
        if (ann.type !== "word_info") continue;
        const wordText = (ann.text ?? ann.word ?? "").trim();
        if (!wordText) continue;

        const rawStart = parseOffsetToMs(ann.start_offset ?? ann.startOffset);
        const rawEnd = parseOffsetToMs(ann.end_offset ?? ann.endOffset);
        const startMs = Math.max(cursorMs, rawStart ?? cursorMs);
        const endMs = Math.max(startMs + 60, rawEnd ?? startMs + 240);

        out.push({ word: wordText, startMs, endMs });
        cursorMs = startMs;
      }
    }
  }
  return normalizeTimedWords(out, durationMs);
}

async function fetchJsonWithTimeout<T>(
  url: string,
  init: RequestInit,
  timeoutMs: number,
): Promise<T> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const res = await fetch(url, {
      ...init,
      signal: controller.signal,
    });
    const text = await res.text();
    if (!res.ok) {
      throw new Error(`HTTP ${res.status}: ${text.slice(0, 400)}`);
    }
    return JSON.parse(text) as T;
  } finally {
    clearTimeout(timer);
  }
}

async function postGeminiInteraction(
  apiKey: string,
  payload: Record<string, unknown>,
  timeoutMs = 120_000,
): Promise<InteractionResponseShape> {
  return fetchJsonWithTimeout<InteractionResponseShape>(
    GEMINI_INTERACTIONS_URL,
    {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "x-goog-api-key": apiKey,
      },
      body: JSON.stringify(payload),
    },
    timeoutMs,
  );
}

function buildTextRefinementInstruction(
  languageCode: string,
  indexedWords: string,
): string {
  const normalized = languageCode.trim().toLowerCase();
  const scriptRule =
    normalized === "hinglish"
      ? "Convert all spoken Hindi/Hinglish into crisp, natural viral creator Roman/Latin Hinglish script (e.g. 'Namaste dosto, aaj ka video dekhna') with natural English casing — do NOT output Devanagari."
      : normalized === "hi"
      ? "Enforce accurate Devanagari Unicode spelling for Hindi words while keeping well-known English brand/technical nouns crisp."
      : normalized === "mr"
      ? "Enforce accurate Devanagari Marathi Unicode spelling."
      : normalized === "ta"
      ? "Enforce accurate Tamil Unicode script."
      : normalized === "te"
      ? "Enforce accurate Telugu Unicode script."
      : normalized === "bn"
      ? "Enforce accurate Bengali Unicode script."
      : normalized === "gu"
      ? "Enforce accurate Gujarati Unicode script."
      : normalized === "auto"
      ? "Keep the detected language/script natural and fix phonetic typos, proper nouns, slang, and punctuation."
      : `Refine text cleanly in '${normalized}' using proper standard spelling and natural creator subtitle punctuation.`;

  return [
    "You are an expert Bitz AI video subtitle editor.",
    scriptRule,
    "Task: Inspect the indexed Pass-1 word sequence below and return JSON containing 'spans' covering every index cleanly from 0 to N-1 without omitting words or reversing indices.",
    "Rules:",
    "1) Keep spans tight (1 to 4 words each) so existing word-level timestamps remain synced to speech.",
    "2) Fix phonetic ASR typos, split/merged words, brand names, numbers, and punctuation.",
    "3) Do NOT invent extra words that were not spoken.",
    "",
    `Pass-1 indexed words:\n${indexedWords}`,
  ].join("\n");
}

export interface RefineSpan {
  startIdx: number;
  endIdx: number;
  text: string;
}

export function applyRefinedSpans(
  pass1: TimedWord[],
  spans: RefineSpan[],
): TimedWord[] {
  if (pass1.length === 0 || spans.length === 0) return pass1;

  const sorted = [...spans]
    .filter(
      (s) =>
        Number.isInteger(s.startIdx) &&
        Number.isInteger(s.endIdx) &&
        s.startIdx >= 0 &&
        s.endIdx >= s.startIdx &&
        s.endIdx < pass1.length &&
        typeof s.text === "string" &&
        s.text.trim().length > 0,
    )
    .sort((a, b) => a.startIdx - b.startIdx);

  if (sorted.length === 0) return pass1;

  const merged: TimedWord[] = [];
  let nextIdx = 0;

  for (const span of sorted) {
    if (span.startIdx < nextIdx) continue;
    while (nextIdx < span.startIdx) {
      merged.push(pass1[nextIdx]);
      nextIdx++;
    }

    const spanStartMs = pass1[span.startIdx].startMs;
    const spanEndMs = pass1[span.endIdx].endMs;
    merged.push(...distributeWordsAcrossSpan(span.text, spanStartMs, spanEndMs));
    nextIdx = span.endIdx + 1;
  }

  while (nextIdx < pass1.length) {
    merged.push(pass1[nextIdx]);
    nextIdx++;
  }

  return normalizeTimedWords(merged, 0);
}

async function transcribeWithCloudflareFreeTier(params: {
  accountId: string;
  apiToken: string;
  audioBase64: string;
  languageCode: string;
  durationMs: number;
  fetcher?: typeof fetchJsonWithTimeout;
}): Promise<{ transcript: string; words: TimedWord[]; detectedLanguage: string }> {
  const { accountId, apiToken, audioBase64, languageCode, durationMs } = params;
  const doFetch = params.fetcher ?? fetchJsonWithTimeout;
  const url = `https://api.cloudflare.com/client/v4/accounts/${accountId}/ai/run/${CLOUDFLARE_WHISPER_MODEL}`;

  const whisperLang = toWhisperLanguageCode(languageCode);
  const initialPrompt = buildWhisperInitialPrompt(languageCode);
  const baseBody: Record<string, unknown> = {
    audio: audioBase64,
    task: "transcribe",
    vad_filter: true,
    ...(whisperLang ? { language: whisperLang } : {}),
    ...(initialPrompt ? { initial_prompt: initialPrompt } : {}),
  };

  let rawResponse: CloudflareWhisperResponse;
  try {
    rawResponse = await doFetch<CloudflareWhisperResponse>(
      url,
      {
        method: "POST",
        headers: {
          Authorization: `Bearer ${apiToken}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify(baseBody),
      },
      120_000,
    );
  } catch (err) {
    const msg = err instanceof Error ? err.message : String(err);
    // Retry once without optional hints if Cloudflare rejects language/initial_prompt.
    if (msg.includes("HTTP 400") && (whisperLang || initialPrompt)) {
      rawResponse = await doFetch<CloudflareWhisperResponse>(
        url,
        {
          method: "POST",
          headers: {
            Authorization: `Bearer ${apiToken}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            audio: audioBase64,
            task: "transcribe",
            vad_filter: true,
          }),
        },
        120_000,
      );
    } else {
      throw err;
    }
  }

  if (rawResponse.success === false) {
    const errDetail = rawResponse.errors?.map((e) => e.message).join("; ") || "Cloudflare Workers AI request failed.";
    throw new Error(errDetail);
  }

  const extracted = extractCloudflareTimedWords(rawResponse, durationMs);
  return {
    transcript: extracted.transcript,
    words: extracted.words,
    detectedLanguage: extracted.detectedLanguage || languageCode,
  };
}

async function transcribeWithGeminiFreeTier(params: {
  apiKey: string;
  audioBase64: string;
  mimeType: string;
  languageCode: string;
  durationMs: number;
  poster?: typeof postGeminiInteraction;
}): Promise<{ transcript: string; words: TimedWord[] }> {
  const { apiKey, audioBase64, mimeType, languageCode, durationMs } = params;
  const poster = params.poster ?? postGeminiInteraction;
  const languageCodes = toGeminiBcp47Codes(languageCode);

  let pass1Response: InteractionResponseShape;
  try {
    pass1Response = await poster(apiKey, {
      model: "models/gemini-3.5-transcribe",
      input: [
        {
          type: "audio",
          data: audioBase64,
          mime_type: mimeType,
        },
      ],
      generation_config: {
        transcription_config: {
          language_codes: languageCodes,
          mode: {
            type: "verbatim",
            timestamp_granularities: ["word"],
          },
        },
      },
    });
  } catch (err) {
    if (languageCodes.length > 0) {
      pass1Response = await poster(apiKey, {
        model: "models/gemini-3.5-transcribe",
        input: [
          {
            type: "audio",
            data: audioBase64,
            mime_type: mimeType,
          },
        ],
        generation_config: {
          transcription_config: {
            language_codes: [],
            mode: {
              type: "verbatim",
              timestamp_granularities: ["word"],
            },
          },
        },
      });
    } else {
      throw err;
    }
  }

  const words = extractGeminiTimedWords(pass1Response, durationMs);
  const rawTranscript = extractResponseText(pass1Response);
  return {
    transcript: rawTranscript || words.map((w) => w.word).join(" "),
    words,
  };
}

async function polishWordsTextOnlyWithGeminiFlashLite(params: {
  apiKey: string;
  words: TimedWord[];
  languageCode: string;
  poster?: typeof postGeminiInteraction;
}): Promise<TimedWord[] | null> {
  const { apiKey, words, languageCode } = params;
  const poster = params.poster ?? postGeminiInteraction;
  if (words.length === 0 || words.length > 900) return null;

  const indexedSummary = words.map((w, idx) => `${idx}:${w.word}`).join(" ");
  // Lightweight text-only polish via Gemini 3.5 Flash-Lite (₹0 Free Tier; no duplicate audio tokens).
  // Phase 4 optional Ultra-Pro mode can restore audio-grounded gemini-4-hydrogen here.
  const refineResp = await poster(
    apiKey,
    {
      model: "gemini-3.5-flash-lite",
      input: buildTextRefinementInstruction(languageCode, indexedSummary),
      response_format: {
        type: "text",
        mime_type: "application/json",
        schema: {
          type: "object",
          properties: {
            spans: {
              type: "array",
              items: {
                type: "object",
                properties: {
                  startIdx: { type: "integer" },
                  endIdx: { type: "integer" },
                  text: { type: "string" },
                },
                required: ["startIdx", "endIdx", "text"],
              },
            },
          },
          required: ["spans"],
        },
      },
    },
    45_000,
  );

  const jsonText = extractResponseText(refineResp);
  if (!jsonText) return null;
  const parsed = JSON.parse(jsonText) as { spans?: RefineSpan[] };
  if (!Array.isArray(parsed.spans) || parsed.spans.length === 0) return null;
  return applyRefinedSpans(words, parsed.spans);
}

/**
 * Dual Free-Tier ASR Cascade for CapBitz Bitz AI:
 * 1) Uses Cloudflare Workers AI Free Tier (~10,000 Neurons/day ≈ 3.5+ hrs/day free)
 *    with @cf/openai/whisper-large-v3-turbo when configured.
 * 2) Automatically cascades to Google AI Studio Free Tier (gemini-3.5-transcribe)
 *    if Cloudflare hits daily quota/429 or is not configured.
 * 3) Applies text-only Gemini 3.5 Flash-Lite polish (₹0 Free Tier) when CAPBITZ_GEMINI_API_KEY
 *    is available — crucial for Hinglish Romanization, Indic spelling, and punctuation.
 */
export async function runFreeTierTranscription(
  params: FreeTierTranscriptionParams,
  deps?: {
    cfFetcher?: typeof fetchJsonWithTimeout;
    geminiPoster?: typeof postGeminiInteraction;
  },
): Promise<TranscriptionResult> {
  const cfAccount = (params.cloudflareAccountId ?? "").trim();
  const cfToken = (params.cloudflareApiToken ?? "").trim();
  const geminiKey = (params.geminiApiKey ?? "").trim();
  const hasCloudflare = cfAccount.length > 0 && cfToken.length > 0;
  const hasGemini = geminiKey.length > 0;

  if (!hasCloudflare && !hasGemini) {
    throw new Error(
      "No ASR provider configured. Set CLOUDFLARE_ACCOUNT_ID/CLOUDFLARE_API_TOKEN and/or CAPBITZ_GEMINI_API_KEY.",
    );
  }

  let transcript = "";
  let words: TimedWord[] = [];
  let detectedLanguage = params.languageCode;
  let primaryTag = "";
  let cloudflareErr: unknown = null;

  if (hasCloudflare) {
    try {
      const cf = await transcribeWithCloudflareFreeTier({
        accountId: cfAccount,
        apiToken: cfToken,
        audioBase64: params.audioBase64,
        languageCode: params.languageCode,
        durationMs: params.durationMs,
        fetcher: deps?.cfFetcher,
      });
      transcript = cf.transcript;
      words = cf.words;
      detectedLanguage = cf.detectedLanguage;
      primaryTag = "cf-whisper-large-v3-turbo";
    } catch (err) {
      cloudflareErr = err;
      if (!hasGemini) throw err;
    }
  }

  if (!primaryTag && hasGemini) {
    try {
      const gem = await transcribeWithGeminiFreeTier({
        apiKey: geminiKey,
        audioBase64: params.audioBase64,
        mimeType: params.mimeType,
        languageCode: params.languageCode,
        durationMs: params.durationMs,
        poster: deps?.geminiPoster,
      });
      transcript = gem.transcript;
      words = gem.words;
      primaryTag = "gemini-3.5-transcribe";
    } catch (gemErr) {
      if (cloudflareErr) {
        const cfMsg = cloudflareErr instanceof Error ? cloudflareErr.message : String(cloudflareErr);
        const gemMsg = gemErr instanceof Error ? gemErr.message : String(gemErr);
        throw new Error(`Free-tier ASR providers exhausted. Cloudflare: ${cfMsg} | Gemini: ${gemMsg}`);
      }
      throw gemErr;
    }
  }

  let modelPipeline = primaryTag;

  if (hasGemini && words.length > 0 && words.length <= 900) {
    try {
      const polished = await polishWordsTextOnlyWithGeminiFlashLite({
        apiKey: geminiKey,
        words,
        languageCode: params.languageCode,
        poster: deps?.geminiPoster,
      });
      if (polished && polished.length > 0) {
        words = polished;
        transcript = polished.map((w) => w.word).join(" ");
        modelPipeline = `${primaryTag}+gemini-3.5-flash-lite`;
      }
    } catch {
      // Preserve Pass-1 timed words silently if Gemini Flash-Lite hits RPM limit.
    }
  }

  return {
    transcript,
    words,
    detectedLanguage,
    modelPipeline,
  };
}

export async function runHighAccuracyTranscription(params: {
  apiKey: string;
  audioBase64: string;
  mimeType: string;
  languageCode: string;
  durationMs: number;
}): Promise<TranscriptionResult> {
  return runFreeTierTranscription({
    geminiApiKey: params.apiKey,
    audioBase64: params.audioBase64,
    mimeType: params.mimeType,
    languageCode: params.languageCode,
    durationMs: params.durationMs,
  });
}
