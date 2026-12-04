import 'package:whisper_ggml/whisper_ggml.dart';

import '../../domain/entities/caption_cue.dart';
import '../../domain/entities/caption_style_config.dart';

/// Segments raw Whisper speech recognition output into timed [CaptionCue] items
/// tailored to [CaptionDensity] (short-form 1-3 word Reels vs full lines).
abstract final class CueSegmenter {
  static final RegExp _noiseTagRegex = RegExp(
    r'^\s*(\[.*?\]|\(.*?\))\s*$',
    caseSensitive: false,
  );

  /// Converts [segments] returned by `whisper.cpp` into non-overlapping [CaptionCue]s.
  static List<CaptionCue> fromWhisperSegments({
    required List<WhisperTranscribeSegment> segments,
    required CaptionDensity density,
    required int totalDurationMs,
    String idPrefix = 'cue',
  }) {
    final cues = <CaptionCue>[];
    var cueIndex = 1;
    var cursorFloorMs = 0;

    for (final seg in segments) {
      final cleaned = _cleanTranscriptText(seg.text);
      if (cleaned.isEmpty) continue;

      final rawStart = seg.fromTs.inMilliseconds.clamp(0, totalDurationMs);
      var startMs = rawStart < cursorFloorMs ? cursorFloorMs : rawStart;
      var endMs = seg.toTs.inMilliseconds.clamp(startMs + 250, totalDurationMs);
      if (endMs <= startMs) {
        endMs = (startMs + 600).clamp(startMs + 200, totalDurationMs);
      }
      if (endMs <= startMs) continue;

      final words = cleaned
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .toList();
      if (words.isEmpty) continue;

      final maxWordsPerChunk = switch (density) {
        CaptionDensity.shortFormReels => 3,
        CaptionDensity.standardSubtitles => 8,
      };
      final maxCharsPerChunk = switch (density) {
        CaptionDensity.shortFormReels => 22,
        CaptionDensity.standardSubtitles => 48,
      };

      final chunks = _chunkWords(
        words,
        maxWords: maxWordsPerChunk,
        maxChars: maxCharsPerChunk,
      );

      final segmentDuration = (endMs - startMs).clamp(250, 3600000);
      final totalWeight = chunks.fold<int>(
        0,
        (sum, chunk) => sum + chunk.join(' ').length.clamp(1, 120),
      );

      var chunkStart = startMs;
      for (var i = 0; i < chunks.length; i++) {
        final chunkText = chunks[i].join(' ');
        final weight = chunkText.length.clamp(1, 120);
        final chunkDur = i == chunks.length - 1
            ? (endMs - chunkStart).clamp(180, segmentDuration)
            : ((segmentDuration * weight) / totalWeight).round().clamp(
                180,
                segmentDuration,
              );
        final chunkEnd = i == chunks.length - 1
            ? endMs
            : (chunkStart + chunkDur).clamp(chunkStart + 180, endMs);

        cues.add(
          CaptionCue(
            id: '$idPrefix-$cueIndex',
            startMs: chunkStart,
            endMs: chunkEnd,
            text: chunkText,
            words: CaptionCue.estimateWordTimings(
              text: chunkText,
              startMs: chunkStart,
              endMs: chunkEnd,
            ),
          ),
        );
        cueIndex++;
        chunkStart = chunkEnd;
      }

      cursorFloorMs = endMs;
    }

    return cues;
  }

  static String _cleanTranscriptText(String raw) {
    final trimmed = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (trimmed.isEmpty || _noiseTagRegex.hasMatch(trimmed)) {
      return '';
    }
    return trimmed;
  }

  static List<List<String>> _chunkWords(
    List<String> words, {
    required int maxWords,
    required int maxChars,
  }) {
    final chunks = <List<String>>[];
    var current = <String>[];
    var currentChars = 0;

    for (final word in words) {
      final projectedChars = current.isEmpty
          ? word.length
          : currentChars + 1 + word.length;
      if (current.isNotEmpty &&
          (current.length >= maxWords || projectedChars > maxChars)) {
        chunks.add(current);
        current = <String>[word];
        currentChars = word.length;
      } else {
        current.add(word);
        currentChars = projectedChars;
      }
    }

    if (current.isNotEmpty) {
      chunks.add(current);
    }
    return chunks;
  }
}
