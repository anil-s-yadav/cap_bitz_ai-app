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

const GEMINI_INTERACTIONS_URL =
  "https://generativelanguage.googleapis.com/v1beta/interactions";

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

function extractTimedWords(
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
        const endCandidate = rawEnd ?? startMs + 240;
        const endMs = Math.max(startMs + 60, endCandidate);
        const cappedEnd =
          durationMs > 0 ? Math.min(endMs, durationMs) : endMs;
        const finalStart = Math.min(startMs, Math.max(0, cappedEnd - 60));

        out.push({
          word: wordText,
          startMs: finalStart,
          endMs: Math.max(finalStart + 60, cappedEnd),
        });
        cursorMs = Math.max(finalStart + 60, cappedEnd);
      }
    }
  }
  return out;
}

async function postInteraction(
  apiKey: string,
  payload: Record<string, unknown>,
  timeoutMs = 120_000,
): Promise<InteractionResponseShape> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const res = await fetch(GEMINI_INTERACTIONS_URL, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "x-goog-api-key": apiKey,
      },
      body: JSON.stringify(payload),
      signal: controller.signal,
    });
    const text = await res.text();
    if (!res.ok) {
      throw new Error(`Gemini API HTTP ${res.status}: ${text.slice(0, 400)}`);
    }
    return JSON.parse(text) as InteractionResponseShape;
  } finally {
    clearTimeout(timer);
  }
}

function buildRefinementInstruction(
  languageCode: string,
  indexedWords: string,
): string {
  const normalized = languageCode.trim().toLowerCase();
  const scriptRule =
    normalized === "hinglish"
      ? "Output clean viral creator Hinglish in natural Roman/Latin script (e.g. 'Namaste dosto, aaj ka video dekhna') paired with natural English casing — do NOT use Devanagari."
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
      ? "Match the naturally spoken language and script faithfully, fixing phonetic typos, proper nouns, slang, and punctuation."
      : `Transcribe cleanly in '${normalized}' using its proper standard script, accurate spelling, and natural creator subtitle punctuation.`;

  return [
    "You are an expert video subtitle editor refining ASR word output against the original audio.",
    "Listen carefully to the attached audio and inspect the indexed Pass-1 word sequence below.",
    scriptRule,
    "Task: Return JSON containing an ordered array 'spans' covering every index cleanly from 0 to N-1 without omitting words or reversing indices.",
    "For each consecutive group of 1 or more Pass-1 indices [startIdx..endIdx], output the corrected phrase text matching what is actually spoken at that exact moment in the audio.",
    "Rules:",
    "1) Keep spans tight (1 to 4 words each) so word-level timestamps remain locked to speech.",
    "2) Fix misheard words, broken compound words, slang, tech/brand terms, numbers, and punctuation.",
    "3) Do NOT invent extra narration that was not spoken.",
    "",
    `Pass-1 indexed words:\n${indexedWords}`,
  ].join("\n");
}

interface RefineSpan {
  startIdx: number;
  endIdx: number;
  text: string;
}

function applyRefinedSpans(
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
    const tokens = span.text
      .trim()
      .split(/\s+/)
      .filter((t) => t.length > 0);
    if (tokens.length === 0) {
      nextIdx = span.endIdx + 1;
      continue;
    }

    const totalDur = Math.max(80 * tokens.length, spanEndMs - spanStartMs);
    const totalWeight = tokens.reduce(
      (acc, tok) => acc + Math.max(1, tok.length),
      0,
    );

    let cursor = spanStartMs;
    for (let k = 0; k < tokens.length; k++) {
      const tok = tokens[k];
      const weight = Math.max(1, tok.length);
      const isLast = k === tokens.length - 1;
      const wordDur = isLast
        ? Math.max(60, spanEndMs - cursor)
        : Math.max(60, Math.round((totalDur * weight) / totalWeight));
      const wordEnd = isLast
        ? Math.max(cursor + 60, spanEndMs)
        : Math.min(Math.max(cursor + 60, spanEndMs), cursor + wordDur);

      merged.push({
        word: tok,
        startMs: cursor,
        endMs: wordEnd,
      });
      cursor = wordEnd;
    }

    nextIdx = span.endIdx + 1;
  }

  while (nextIdx < pass1.length) {
    merged.push(pass1[nextIdx]);
    nextIdx++;
  }

  // Enforce strict monotonic non-decreasing timestamps after alignment.
  let monotonicFloor = 0;
  return merged.map((item) => {
    const startMs = Math.max(monotonicFloor, item.startMs);
    const endMs = Math.max(startMs + 60, item.endMs);
    monotonicFloor = startMs;
    return {
      word: item.word,
      startMs,
      endMs,
    };
  });
}

export async function runHighAccuracyTranscription(params: {
  apiKey: string;
  audioBase64: string;
  mimeType: string;
  languageCode: string;
  durationMs: number;
}): Promise<TranscriptionResult> {
  const { apiKey, audioBase64, mimeType, languageCode, durationMs } = params;
  let languageCodes = toGeminiBcp47Codes(languageCode);

  let pass1Response: InteractionResponseShape;
  try {
    pass1Response = await postInteraction(apiKey, {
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
    // Fallback to pure auto-detection if a regional BCP-47 hint was rejected.
    if (languageCodes.length > 0) {
      languageCodes = [];
      pass1Response = await postInteraction(apiKey, {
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

  const pass1Words = extractTimedWords(pass1Response, durationMs);
  const rawTranscript = extractResponseText(pass1Response);

  if (pass1Words.length === 0) {
    return {
      transcript: rawTranscript,
      words: [],
      detectedLanguage: languageCode,
      modelPipeline: "gemini-3.5-transcribe",
    };
  }

  // Pass 2: Contextual audio + script accuracy refinement anchored onto
  // Pass-1 acoustic word boundaries (protects against word-timestamp accuracy drop).
  if (pass1Words.length <= 900) {
    try {
      const indexedSummary = pass1Words
        .map((w, idx) => `${idx}:${w.word}`)
        .join(" ");
      const refineResp = await postInteraction(
        apiKey,
        {
          model: "gemini-4-hydrogen",
          input: [
            {
              type: "text",
              text: buildRefinementInstruction(languageCode, indexedSummary),
            },
            {
              type: "audio",
              data: audioBase64,
              mime_type: mimeType,
            },
          ],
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
        60_000,
      );

      const jsonText = extractResponseText(refineResp);
      if (jsonText) {
        const parsed = JSON.parse(jsonText) as { spans?: RefineSpan[] };
        if (Array.isArray(parsed.spans) && parsed.spans.length > 0) {
          const refined = applyRefinedSpans(pass1Words, parsed.spans);
          return {
            transcript: refined.map((w) => w.word).join(" "),
            words: refined,
            detectedLanguage: languageCode,
            modelPipeline: "gemini-3.5-transcribe+gemini-4-hydrogen",
          };
        }
      }
    } catch {
      // Fall back silently to Pass-1 verbatim word-timed output on any refine hiccup.
    }
  }

  return {
    transcript: rawTranscript || pass1Words.map((w) => w.word).join(" "),
    words: pass1Words,
    detectedLanguage: languageCode,
    modelPipeline: "gemini-3.5-transcribe",
  };
}
