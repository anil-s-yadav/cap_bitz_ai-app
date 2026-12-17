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

export interface CaptionCueInput {
  id: string;
  text: string;
  startMs: number;
  endMs: number;
}

export interface TranslatedCueOutput {
  id: string;
  text: string;
  startMs: number;
  endMs: number;
  words: TimedWord[];
}

const GEMINI_INTERACTIONS_URL =
  "https://generativelanguage.googleapis.com/v1beta/interactions";
const CLOUDFLARE_WHISPER_MODEL = "@cf/openai/whisper-large-v3-turbo";

/**
 * Detects upstream HTTP 429 / quota exhaustion / rate-limit errors so retry
 * loops fail fast and trip shared circuit breakers instead of burning quota.
 */
export function isQuotaOrRateLimitError(error: unknown): boolean {
  const msg = (error instanceof Error ? error.message : String(error)).toLowerCase();
  return (
    msg.includes("429") ||
    msg.includes("resource_exhausted") ||
    msg.includes("quota") ||
    msg.includes("rate limit") ||
    msg.includes("too many requests") ||
    msg.includes("daily free neuron")
  );
}

const LANGUAGE_NAME_MAP: Record<string, string> = {
  auto: "the spoken language",
  hinglish: "Hinglish (natural conversational Hindi + English in Roman/Latin script, NO Devanagari)",
  en: "English",
  hi: "Hindi (Devanagari script)",
  mr: "Marathi (Devanagari script)",
  ta: "Tamil",
  te: "Telugu",
  bn: "Bengali",
  gu: "Gujarati",
  kn: "Kannada",
  ml: "Malayalam",
  pa: "Punjabi (Gurmukhi script)",
  as: "Assamese",
  or: "Odia",
  ne: "Nepali",
  sa: "Sanskrit",
  sd: "Sindhi",
  ur: "Urdu",
  af: "Afrikaans",
  sq: "Albanian",
  am: "Amharic",
  ar: "Arabic",
  hy: "Armenian",
  az: "Azerbaijani",
  ba: "Bashkir",
  eu: "Basque",
  be: "Belarusian",
  bs: "Bosnian",
  br: "Breton",
  bg: "Bulgarian",
  ca: "Catalan",
  zh: "Chinese (Simplified)",
  "zh-tw": "Chinese (Traditional)",
  yue: "Cantonese",
  hr: "Croatian",
  cs: "Czech",
  da: "Danish",
  nl: "Dutch",
  et: "Estonian",
  fo: "Faroese",
  fi: "Finnish",
  fr: "French",
  gl: "Galician",
  ka: "Georgian",
  de: "German",
  el: "Greek",
  ht: "Haitian Creole",
  "ht-ht": "Haitian Creole",
  ha: "Hausa",
  haw: "Hawaiian",
  he: "Hebrew",
  hu: "Hungarian",
  is: "Icelandic",
  id: "Indonesian",
  ia: "Interlingua",
  ga: "Irish",
  it: "Italian",
  ja: "Japanese",
  jw: "Javanese",
  jv: "Javanese",
  kk: "Kazakh",
  "kk-kz": "Kazakh (Cyrillic)",
  km: "Khmer",
  ko: "Korean",
  lo: "Lao",
  la: "Latin",
  lv: "Latvian",
  ln: "Lingala",
  lt: "Lithuanian",
  lb: "Luxembourgish",
  mk: "Macedonian",
  mg: "Malagasy",
  ms: "Malay",
  mt: "Maltese",
  mi: "Maori",
  mn: "Mongolian",
  mo: "Romanian (Moldovan)",
  my: "Myanmar (Burmese)",
  no: "Norwegian",
  nn: "Norwegian Nynorsk",
  oc: "Occitan",
  ps: "Pashto",
  fa: "Persian",
  pl: "Polish",
  pt: "Portuguese",
  ro: "Romanian",
  ru: "Russian",
  sr: "Serbian",
  sn: "Shona",
  si: "Sinhala",
  sk: "Slovak",
  sl: "Slovenian",
  so: "Somali",
  es: "Spanish",
  su: "Sundanese",
  sw: "Swahili",
  sv: "Swedish",
  tl: "Tagalog",
  tg: "Tajik",
  tt: "Tatar",
  th: "Thai",
  bo: "Tibetan",
  tr: "Turkish",
  tk: "Turkmen",
  uk: "Ukrainian",
  uz: "Uzbek",
  vi: "Vietnamese",
  cy: "Welsh",
  yi: "Yiddish",
  yo: "Yoruba",
};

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
  jw: ["jv-ID"],
  jv: ["jv-ID"],
  kk: ["kk-KZ"],
  "kk-kz": ["kk-KZ"],
  ko: ["ko-KR"],
  ky: ["ky-KG"],
  lv: ["lv-LV"],
  lt: ["lt-LT"],
  mk: ["mk-MK"],
  ms: ["ms-MY"],
  mt: ["mt-MT"],
  mn: ["mn-MN"],
  mo: ["ro-MD"],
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
  ur: ["ur-IN", "ur-PK"],
  uz: ["uz-UZ"],
  vi: ["vi-VN"],
  zh: ["cmn-Hans-CN"],
  "zh-tw": ["cmn-Hant-TW"],
};

export function toGeminiBcp47Codes(languageCode: string): string[] {
  const key = languageCode.trim().toLowerCase();
  return BCP47_MAP[key] ?? [];
}

export function getTargetLanguageLabel(languageCode: string): string {
  const key = languageCode.trim().toLowerCase();
  return LANGUAGE_NAME_MAP[key] ?? key;
}

/**
 * Normalizes a CapBitz language code for Whisper's source `language` parameter.
 * Returns `undefined` when auto-detection should inspect the spoken audio freely
 * (for example, `'auto'` or `'en'` where forcing `'en'` on Hindi audio yields broken Hindi).
 */
export function toWhisperLanguageCode(
  languageCode: string,
  allowEnglishHint = true,
): string | undefined {
  const key = languageCode.trim().toLowerCase();
  if (!key || key === "auto") return undefined;
  if (!allowEnglishHint && key === "en") return undefined;
  if (key === "hinglish") return "hi";
  if (key === "mo") return "ro";
  const base = key.split(/[-_]/)[0];
  return base.length >= 2 && base.length <= 3 ? base : undefined;
}

function baseLang(code?: string): string {
  const clean = (code ?? "").trim().toLowerCase();
  if (!clean) return "";
  if (clean === "hinglish") return "hi";
  return clean.split(/[-_]/)[0];
}

export function containsNonAsciiLetterScript(text: string): boolean {
  // Matches Indic, Arabic/Urdu, Cyrillic, Thai, Hangul, Kana, and Han scripts.
  return /[\u0400-\u052F\u0600-\u06FF\u0900-\u0DFF\u0E00-\u0E7F\u3040-\u30FF\u4E00-\u9FFF\uAC00-\uD7AF]/.test(
    text,
  );
}

function buildWhisperInitialPrompt(languageCode: string): string | undefined {
  const key = languageCode.trim().toLowerCase();
  if (key === "hinglish") {
    return "Namaste dosto, welcome back! Aaj ke video mein dekhte hain step by step.";
  }
  if (key === "hi") {
    return "नमस्ते दोस्तों, आज के वीडियो में आपका स्वागत है।";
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
  detectedSourceLang?: string,
): string {
  const normalized = languageCode.trim().toLowerCase();
  const targetLabel = getTargetLanguageLabel(normalized);

  if (normalized === "hinglish") {
    return [
      "You are an expert Bitz AI video subtitle translator & editor.",
      `Target output language: ${targetLabel}.`,
      "Convert or translate EVERY spoken phrase into crisp viral creator Roman/Latin Hinglish script (for example: 'Namaste dosto, aaj ka video dekhna'). Never output Devanagari or Arabic/Urdu script.",
      "Task: Inspect the indexed Pass-1 words below and return JSON containing 'spans' covering indices 0 to N-1 in exact chronological order.",
      "Rules:",
      "1) Keep spans tight (1 to 6 spoken words mapped cleanly per phrase) so timestamps stay locked to the video.",
      "2) Do NOT leave any Devanagari/non-Latin characters when Hinglish was requested.",
      "",
      `Pass-1 indexed words:\n${indexedWords}`,
    ].join("\n");
  }

  if (normalized === "auto") {
    return [
      "You are an expert Bitz AI video subtitle editor.",
      "Keep the speaker's detected language & natural script. Fix phonetic ASR typos, split/merged words, brand names, and punctuation.",
      "Task: Return JSON containing 'spans' covering indices 0 to N-1 cleanly in chronological order without inventing new ideas.",
      "",
      `Pass-1 indexed words:\n${indexedWords}`,
    ].join("\n");
  }

  const detectedHint = detectedSourceLang ? ` (ASR source language detected: ${detectedSourceLang})` : "";
  return [
    "You are an expert Bitz AI video subtitle translator & editor.",
    `CRITICAL REQUIREMENT: Output EVERY subtitle span STRICTLY in ${targetLabel}${detectedHint}.`,
    `If the Pass-1 words are in ANY different language or script (for example Hindi/Urdu/regional audio when ${targetLabel} subtitles are requested), you MUST accurately TRANSLATE the meaning clause-by-clause into natural, fluent ${targetLabel}. NEVER return untranslated source words or foreign script.`,
    `If the Pass-1 words are already spoken in ${targetLabel}, polish ASR spelling, proper nouns, casing, and creator subtitle punctuation cleanly in ${targetLabel}.`,
    "Task: Inspect the indexed Pass-1 words below and return JSON containing 'spans' covering every index cleanly from 0 to N-1 in chronological order.",
    "Rules:",
    "1) Keep each span aligned cleanly to a short natural phrase/clause [startIdx..endIdx] so captions remain synchronized with the video speech.",
    "2) Every word inside every span['text'] MUST read cleanly in " + targetLabel + ".",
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
  task?: "transcribe" | "translate";
  sourceLanguageOverride?: string;
  fetcher?: typeof fetchJsonWithTimeout;
}): Promise<{ transcript: string; words: TimedWord[]; detectedLanguage: string }> {
  const { accountId, apiToken, audioBase64, languageCode, durationMs } = params;
  const doFetch = params.fetcher ?? fetchJsonWithTimeout;
  const url = `https://api.cloudflare.com/client/v4/accounts/${accountId}/ai/run/${CLOUDFLARE_WHISPER_MODEL}`;
  const task = params.task ?? "transcribe";

  // Critical: When target subtitle language is 'en' or 'auto' under 'transcribe',
  // omit Whisper's source language so non-English audio (e.g. Hindi) is accurately
  // detected rather than forced into broken English-phonetic Hindi.
  const whisperLang =
    params.sourceLanguageOverride !== undefined
      ? params.sourceLanguageOverride || undefined
      : toWhisperLanguageCode(languageCode, false);
  const initialPrompt =
    task === "transcribe" ? buildWhisperInitialPrompt(languageCode) : undefined;

  const baseBody: Record<string, unknown> = {
    audio: audioBase64,
    task,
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
            task,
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
    const errDetail =
      rawResponse.errors?.map((e) => e.message).join("; ") ||
      "Cloudflare Workers AI request failed.";
    throw new Error(errDetail);
  }

  const extracted = extractCloudflareTimedWords(rawResponse, durationMs);
  return {
    transcript: extracted.transcript,
    words: extracted.words,
    detectedLanguage:
      task === "translate" ? "en" : extracted.detectedLanguage || languageCode,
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
  // For 'en'/'auto', let Gemini 3.5 Transcribe auto-detect source speech so
  // Hindi/regional speech transcribes cleanly before Flash-Lite translates.
  const norm = languageCode.trim().toLowerCase();
  const languageCodes =
    norm === "en" || norm === "auto" ? [] : toGeminiBcp47Codes(languageCode);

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
    // Burnout guard: NEVER double-send audio to Gemini on 429/quota or auth errors;
    // only retry without language_codes on a genuine bad-language HTTP 400 error.
    const msg = (err instanceof Error ? err.message : String(err)).toLowerCase();
    const isLanguageArgError =
      msg.includes("http 400") && !isQuotaOrRateLimitError(err);
    if (languageCodes.length > 0 && isLanguageArgError) {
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
  detectedSourceLang?: string;
  poster?: typeof postGeminiInteraction;
}): Promise<TimedWord[] | null> {
  const { apiKey, words, languageCode, detectedSourceLang } = params;
  const poster = params.poster ?? postGeminiInteraction;
  if (words.length === 0) return null;

  // Batch into <=350-word slices so even long chunks get complete translation/polish.
  const BATCH_SIZE = 350;
  const allOutput: TimedWord[] = [];
  let anyChanged = false;

  for (let offset = 0; offset < words.length; offset += BATCH_SIZE) {
    const slice = words.slice(offset, offset + BATCH_SIZE);
    const indexedSummary = slice.map((w, idx) => `${idx}:${w.word}`).join(" ");

    const refineResp = await poster(
      apiKey,
      {
        model: "gemini-3.5-flash-lite",
        input: buildTextRefinementInstruction(
          languageCode,
          indexedSummary,
          detectedSourceLang,
        ),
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
    if (!jsonText) {
      allOutput.push(...slice);
      continue;
    }
    const parsed = JSON.parse(jsonText) as { spans?: RefineSpan[] };
    if (!Array.isArray(parsed.spans) || parsed.spans.length === 0) {
      allOutput.push(...slice);
      continue;
    }
    const refinedSlice = applyRefinedSpans(slice, parsed.spans);
    allOutput.push(...refinedSlice);
    anyChanged = true;
  }

  return anyChanged ? normalizeTimedWords(allOutput, 0) : null;
}

/**
 * Dual Free-Tier ASR + Cross-Language Subtitle Pipeline for Bitz AI:
 * 1) Runs Cloudflare Workers AI Free Tier (@cf/openai/whisper-large-v3-turbo), auto-detecting
 *    spoken language when target is English/Auto so non-English speech isn't corrupted.
 * 2) Cascades seamlessly to Google AI Studio Free Tier (gemini-3.5-transcribe) if Cloudflare hits quota.
 * 3) Runs text-only Gemini 3.5 Flash-Lite polish & cross-language translation (e.g. Hindi speech ->
 *    English captions, Hindi -> Roman Hinglish, or English -> Hindi/regional).
 * 4) If target is English ('en') and output still has non-Latin script (e.g. Gemini Flash-Lite
 *    unavailable), falls back automatically to Cloudflare Whisper native `task: "translate"`.
 */
export async function runFreeTierTranscription(
  params: FreeTierTranscriptionParams,
  deps?: {
    cfFetcher?: typeof fetchJsonWithTimeout;
    geminiPoster?: typeof postGeminiInteraction;
    skipCloudflare?: boolean;
    skipGemini?: boolean;
    onProviderQuotaError?: (
      provider: "cloudflare" | "gemini",
      message: string,
    ) => void | Promise<void>;
  },
): Promise<TranscriptionResult> {
  const cfAccount = (params.cloudflareAccountId ?? "").trim();
  const cfToken = (params.cloudflareApiToken ?? "").trim();
  const geminiKey = (params.geminiApiKey ?? "").trim();
  const hasCloudflare =
    !deps?.skipCloudflare && cfAccount.length > 0 && cfToken.length > 0;
  const hasGemini = !deps?.skipGemini && geminiKey.length > 0;

  if (!hasCloudflare && !hasGemini) {
    throw new Error(
      deps?.skipCloudflare || deps?.skipGemini
        ? "Bitz AI ASR providers are cooling down after quota limits. Please retry shortly."
        : "No ASR provider configured. Set CLOUDFLARE_ACCOUNT_ID/CLOUDFLARE_API_TOKEN and/or CAPBITZ_GEMINI_API_KEY.",
    );
  }

  let transcript = "";
  let words: TimedWord[] = [];
  let detectedLanguage = params.languageCode;
  let primaryTag = "";
  let cloudflareErr: unknown = null;
  let cloudflareQuotaTripped = false;
  let geminiQuotaTripped = false;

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
      const cfMsg = err instanceof Error ? err.message : String(err);
      if (isQuotaOrRateLimitError(err)) {
        cloudflareQuotaTripped = true;
        await deps?.onProviderQuotaError?.("cloudflare", cfMsg);
      }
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
      const gemMsg = gemErr instanceof Error ? gemErr.message : String(gemErr);
      if (isQuotaOrRateLimitError(gemErr)) {
        geminiQuotaTripped = true;
        await deps?.onProviderQuotaError?.("gemini", gemMsg);
      }
      if (cloudflareErr) {
        const cfMsg =
          cloudflareErr instanceof Error
            ? cloudflareErr.message
            : String(cloudflareErr);
        throw new Error(
          `Free-tier ASR providers exhausted. Cloudflare: ${cfMsg} | Gemini: ${gemMsg}`,
        );
      }
      throw gemErr;
    }
  }

  let modelPipeline = primaryTag;
  const targetNorm = params.languageCode.trim().toLowerCase();

  if (hasGemini && !geminiQuotaTripped && words.length > 0) {
    try {
      const polished = await polishWordsTextOnlyWithGeminiFlashLite({
        apiKey: geminiKey,
        words,
        languageCode: params.languageCode,
        detectedSourceLang: detectedLanguage,
        poster: deps?.geminiPoster,
      });
      if (polished && polished.length > 0) {
        words = polished;
        transcript = polished.map((w) => w.word).join(" ");
        modelPipeline = `${primaryTag}+gemini-3.5-flash-lite`;
      }
    } catch (polishErr) {
      const pMsg =
        polishErr instanceof Error ? polishErr.message : String(polishErr);
      if (isQuotaOrRateLimitError(polishErr)) {
        await deps?.onProviderQuotaError?.("gemini", pMsg);
      }
      // Fall through cleanly; if target is 'en' and script is still non-Latin, Cloudflare translate catches it below.
    }
  }

  // Native Cloudflare translation safety net if user requested English subtitles on
  // non-English audio and Flash-Lite wasn't configured or failed to translate it.
  if (
    hasCloudflare &&
    !cloudflareQuotaTripped &&
    targetNorm === "en" &&
    (containsNonAsciiLetterScript(transcript) ||
      (baseLang(detectedLanguage) !== "" &&
        baseLang(detectedLanguage) !== "en" &&
        !modelPipeline.includes("gemini-3.5-flash-lite")))
  ) {
    try {
      const cfTranslated = await transcribeWithCloudflareFreeTier({
        accountId: cfAccount,
        apiToken: cfToken,
        audioBase64: params.audioBase64,
        languageCode: params.languageCode,
        durationMs: params.durationMs,
        task: "translate",
        sourceLanguageOverride: baseLang(detectedLanguage) || "",
        fetcher: deps?.cfFetcher,
      });
      if (cfTranslated.words.length > 0) {
        words = cfTranslated.words;
        transcript = cfTranslated.transcript;
        modelPipeline = "cf-whisper-translate";
      }
    } catch {
      // Keep best available transcript if Cloudflare translate fallback hits quota.
    }
  }

  return {
    transcript,
    words,
    detectedLanguage,
    modelPipeline,
  };
}

/**
 * Translates existing timed subtitle cues cleanly into `targetLanguageCode` via
 * text-only Gemini 3.5 Flash-Lite while keeping exact cue timings locked.
 */
export async function translateCuesWithGeminiFlashLite(
  params: {
    apiKey: string;
    cues: CaptionCueInput[];
    targetLanguageCode: string;
  },
  deps?: {
    geminiPoster?: typeof postGeminiInteraction;
  },
): Promise<TranslatedCueOutput[]> {
  const { apiKey, cues, targetLanguageCode } = params;
  const poster = deps?.geminiPoster ?? postGeminiInteraction;
  if (cues.length === 0) return [];

  const targetLabel = getTargetLanguageLabel(targetLanguageCode);
  const BATCH_SIZE = 45;
  const out: TranslatedCueOutput[] = [];

  for (let offset = 0; offset < cues.length; offset += BATCH_SIZE) {
    const batch = cues.slice(offset, offset + BATCH_SIZE);
    const cueLines = batch
      .map((c, idx) => `${idx}: ${c.text.replace(/\s+/g, " ").trim()}`)
      .join("\n");

    const prompt = [
      "You are an expert Bitz AI video subtitle translator.",
      `Target language: ${targetLabel}.`,
      `Translate EVERY numbered subtitle line strictly into fluent, concise ${targetLabel}.`,
      "Rules:",
      "1) Keep creator subtitle pacing natural and concise (fits mobile video overlay cleanly).",
      `2) EVERY line must be output strictly in ${targetLabel} — never leave foreign source script unless natural loanwords/names.`,
      "3) Preserve all indices 0 to M-1 in order.",
      "",
      `Subtitle lines:\n${cueLines}`,
    ].join("\n");

    const resp = await poster(
      apiKey,
      {
        model: "gemini-3.5-flash-lite",
        input: prompt,
        response_format: {
          type: "text",
          mime_type: "application/json",
          schema: {
            type: "object",
            properties: {
              items: {
                type: "array",
                items: {
                  type: "object",
                  properties: {
                    index: { type: "integer" },
                    text: { type: "string" },
                  },
                  required: ["index", "text"],
                },
              },
            },
            required: ["items"],
          },
        },
      },
      45_000,
    );

    const jsonText = extractResponseText(resp);
    const translatedByIndex = new Map<number, string>();
    if (jsonText) {
      const parsed = JSON.parse(jsonText) as {
        items?: Array<{ index?: number; text?: string }>;
      };
      for (const item of parsed.items ?? []) {
        if (
          typeof item.index === "number" &&
          Number.isInteger(item.index) &&
          typeof item.text === "string" &&
          item.text.trim().length > 0
        ) {
          translatedByIndex.set(item.index, item.text.trim());
        }
      }
    }

    for (let i = 0; i < batch.length; i++) {
      const orig = batch[i];
      const nextText = translatedByIndex.get(i) ?? orig.text;
      out.push({
        id: orig.id,
        text: nextText,
        startMs: orig.startMs,
        endMs: orig.endMs,
        words: distributeWordsAcrossSpan(nextText, orig.startMs, orig.endMs),
      });
    }
  }

  return out;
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
