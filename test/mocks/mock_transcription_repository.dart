import 'package:cap_bitz/domain/entities/caption_cue.dart';
import 'package:cap_bitz/domain/entities/caption_style_config.dart';
import 'package:cap_bitz/domain/entities/media_video_item.dart';
import 'package:cap_bitz/domain/entities/whisper_language.dart';
import 'package:cap_bitz/domain/repositories/transcription_repository.dart';

import 'mock_seed_data.dart';

class MockTranscriptionRepository implements TranscriptionRepository {
  bool _cancelled = false;
  List<CaptionCue> _lastCues = const [];

  @override
  List<CaptionCue> getLastGeneratedCues() => _lastCues;

  @override
  Stream<ProcessingProgressUpdate> runPipeline({
    required MediaVideoItem video,
    required String languageCode,
    required CaptionDensity density,
    required String modelId,
  }) async* {
    _cancelled = false;

    if (!video.hasAudioTrack) {
      await Future<void>.delayed(const Duration(milliseconds: 350));
      throw StateError(
        'No audio stream found in "${video.title}". '
        'Choose a video with spoken audio.',
      );
    }

    for (var i = 1; i <= 5; i++) {
      if (_cancelled) return;
      yield ProcessingProgressUpdate(
        stage: ProcessingStage.extractingAudio,
        progress: (i / 5) * 0.25,
        statusLine: 'FFmpeg: Extracting 16kHz mono PCM WAV...',
      );
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }

    for (var i = 1; i <= 12; i++) {
      if (_cancelled) return;
      final pct = (i / 12 * 100).round();
      yield ProcessingProgressUpdate(
        stage: ProcessingStage.transcribingLocally,
        progress: 0.25 + (i / 12) * 0.60,
        statusLine: 'Bitz AI ($modelId): Decoding segment $pct%',
      );
      await Future<void>.delayed(const Duration(milliseconds: 130));
    }

    for (var i = 1; i <= 3; i++) {
      if (_cancelled) return;
      yield ProcessingProgressUpdate(
        stage: ProcessingStage.preparingCaptions,
        progress: 0.85 + (i / 3) * 0.14,
        statusLine: 'Aligning word timings & safe-zone cues...',
      );
      await Future<void>.delayed(const Duration(milliseconds: 110));
    }

    if (_cancelled) return;

    final resolvedLang = languageCode == 'auto'
        ? video.suggestedLanguageCode
        : languageCode;
    _lastCues = video.id == 'vid_1' && density == CaptionDensity.shortFormReels
        ? MockSeedData.stormSafetyHinglishCues()
        : MockSeedData.cuesForLanguage(
            languageCode: resolvedLang,
            density: density,
            durationMs: video.durationMs,
          );

    yield const ProcessingProgressUpdate(
      stage: ProcessingStage.completed,
      progress: 1.0,
      statusLine: 'Bitz AI captions generated!',
    );
  }

  @override
  Future<void> cancelPipeline() async {
    _cancelled = true;
  }
}
