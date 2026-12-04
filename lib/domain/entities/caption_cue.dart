import 'package:equatable/equatable.dart';

/// Represents a single word with start and end timestamps inside a cue.
class WordTiming extends Equatable {
  const WordTiming({
    required this.word,
    required this.startMs,
    required this.endMs,
  });

  final String word;
  final int startMs;
  final int endMs;

  WordTiming copyWith({String? word, int? startMs, int? endMs}) {
    return WordTiming(
      word: word ?? this.word,
      startMs: startMs ?? this.startMs,
      endMs: endMs ?? this.endMs,
    );
  }

  @override
  List<Object?> get props => [word, startMs, endMs];
}

/// Editable subtitle cue with segment bounds and word-level timing estimates.
class CaptionCue extends Equatable {
  const CaptionCue({
    required this.id,
    required this.startMs,
    required this.endMs,
    required this.text,
    required this.words,
  });

  final String id;
  final int startMs;
  final int endMs;
  final String text;
  final List<WordTiming> words;

  int get durationMs => (endMs - startMs).clamp(0, 3600000);

  /// Generates proportionally distributed [WordTiming] entries from [text].
  static List<WordTiming> estimateWordTimings({
    required String text,
    required int startMs,
    required int endMs,
  }) {
    final rawWords = text
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (rawWords.isEmpty) return const [];

    final totalDuration = (endMs - startMs).clamp(150, 3600000);
    final totalWeight = rawWords.fold<int>(
      0,
      (sum, w) => sum + w.length.clamp(1, 32),
    );
    var cursor = startMs;
    final timings = <WordTiming>[];

    for (var i = 0; i < rawWords.length; i++) {
      final word = rawWords[i];
      final weight = word.length.clamp(1, 32);
      final wordDur = i == rawWords.length - 1
          ? (endMs - cursor).clamp(50, totalDuration)
          : ((totalDuration * weight) / totalWeight).round().clamp(
              50,
              totalDuration,
            );
      final wordEnd = (cursor + wordDur).clamp(
        cursor + 50,
        endMs > cursor ? endMs : cursor + 50,
      );
      timings.add(WordTiming(word: word, startMs: cursor, endMs: wordEnd));
      cursor = wordEnd;
    }
    return timings;
  }

  CaptionCue copyWith({
    String? id,
    int? startMs,
    int? endMs,
    String? text,
    List<WordTiming>? words,
  }) {
    final updatedStart = startMs ?? this.startMs;
    final updatedEnd = endMs ?? this.endMs;
    final updatedText = text ?? this.text;
    return CaptionCue(
      id: id ?? this.id,
      startMs: updatedStart,
      endMs: updatedEnd,
      text: updatedText,
      words:
          words ??
          estimateWordTimings(
            text: updatedText,
            startMs: updatedStart,
            endMs: updatedEnd,
          ),
    );
  }

  @override
  List<Object?> get props => [id, startMs, endMs, text, words];
}
