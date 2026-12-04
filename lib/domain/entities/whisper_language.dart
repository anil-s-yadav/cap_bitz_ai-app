import 'package:equatable/equatable.dart';

/// Represents a Whisper transcription language entry.
class WhisperLanguage extends Equatable {
  const WhisperLanguage({
    required this.code,
    required this.name,
    required this.nativeName,
    this.isPinned = false,
  });

  final String code;
  final String name;
  final String nativeName;
  final bool isPinned;

  @override
  List<Object?> get props => [code, name, nativeName, isPinned];
}

enum ProcessingStage {
  extractingAudio,
  transcribingLocally,
  preparingCaptions,
  completed,
}

extension ProcessingStageInfo on ProcessingStage {
  String get title => switch (this) {
    ProcessingStage.extractingAudio => 'Extracting Audio',
    ProcessingStage.transcribingLocally => 'Transcribing Locally',
    ProcessingStage.preparingCaptions => 'Preparing Captions',
    ProcessingStage.completed => 'Captions Ready',
  };

  String get detail => switch (this) {
    ProcessingStage.extractingAudio => 'FFmpeg 16kHz mono PCM WAV extraction',
    ProcessingStage.transcribingLocally =>
      'CapBitz AI speech recognition (maxContext: 0)',
    ProcessingStage.preparingCaptions =>
      'Aligning word timestamps & safe-zone cues',
    ProcessingStage.completed => 'Opening Caption Editor...',
  };
}

class ProcessingProgressUpdate extends Equatable {
  const ProcessingProgressUpdate({
    required this.stage,
    required this.progress,
    this.statusLine,
  });

  final ProcessingStage stage;
  final double progress;
  final String? statusLine;

  @override
  List<Object?> get props => [stage, progress, statusLine];
}

enum ExportResolution { original, p1080, p720 }

extension ExportResolutionInfo on ExportResolution {
  String get label => switch (this) {
    ExportResolution.original => 'Original',
    ExportResolution.p1080 => '1080p HD',
    ExportResolution.p720 => '720p Fast',
  };

  String get detail => switch (this) {
    ExportResolution.original => 'Preserve source pixel resolution',
    ExportResolution.p1080 => 'Crisp Reels / Shorts standard (1080px)',
    ExportResolution.p720 => 'Faster encode & smaller MP4 size',
  };
}
