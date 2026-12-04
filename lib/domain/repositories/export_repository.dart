import '../entities/caption_project.dart';
import '../entities/whisper_language.dart';

class ExportProgressUpdate {
  const ExportProgressUpdate({
    required this.progress,
    required this.statusLabel,
    this.outputVideoPath,
    this.outputSrtPath,
    this.isCompleted = false,
  });

  final double progress;
  final String statusLabel;
  final String? outputVideoPath;
  final String? outputSrtPath;
  final bool isCompleted;
}

abstract interface class ExportRepository {
  Stream<ExportProgressUpdate> exportProject({
    required CaptionProject project,
    required ExportResolution resolution,
    required bool includeSrt,
  });

  Future<void> cancelExport();
}
