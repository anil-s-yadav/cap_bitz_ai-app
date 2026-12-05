import 'package:cap_bitz/domain/entities/caption_project.dart';
import 'package:cap_bitz/domain/entities/whisper_language.dart';
import 'package:cap_bitz/domain/repositories/export_repository.dart';

class MockExportRepository implements ExportRepository {
  bool _cancelled = false;

  @override
  Stream<ExportProgressUpdate> exportProject({
    required CaptionProject project,
    required ExportResolution resolution,
    required bool includeSrt,
  }) async* {
    _cancelled = false;

    yield const ExportProgressUpdate(
      progress: 0.05,
      statusLabel: 'Preparing ASS script & registering Noto Indic fonts...',
    );
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (_cancelled) return;

    const steps = 16;
    for (var i = 1; i <= steps; i++) {
      if (_cancelled) return;
      final pct = (i / steps * 0.92) + 0.05;
      yield ExportProgressUpdate(
        progress: pct.clamp(0.0, 0.97),
        statusLabel:
            'Burning subtitles (${resolution.label}) • ${(pct * 100).round()}%',
      );
      await Future<void>.delayed(const Duration(milliseconds: 110));
    }

    if (_cancelled) return;
    final sanitizedName = project.title.toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]+'),
      '_',
    );
    yield ExportProgressUpdate(
      progress: 1.0,
      statusLabel: 'Saved MP4 to Gallery & cleaned temp cache',
      outputVideoPath: '/storage/emulated/0/Movies/CapBitz/$sanitizedName.mp4',
      outputSrtPath: includeSrt
          ? '/storage/emulated/0/Documents/CapBitz/$sanitizedName.srt'
          : null,
      isCompleted: true,
    );
  }

  @override
  Future<void> cancelExport() async {
    _cancelled = true;
  }
}
