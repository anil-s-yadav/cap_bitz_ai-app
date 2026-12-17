import '../entities/caption_cue.dart';
import '../entities/caption_style_config.dart';
import '../entities/media_video_item.dart';
import '../entities/whisper_language.dart';

abstract interface class TranscriptionRepository {
  Stream<ProcessingProgressUpdate> runPipeline({
    required MediaVideoItem video,
    required String languageCode,
    required CaptionDensity density,
    required String modelId,
  });

  List<CaptionCue> getLastGeneratedCues();

  String? getLastDetectedLanguageCode();

  Future<List<CaptionCue>> translateCues({
    required List<CaptionCue> cues,
    required String targetLanguageCode,
  });

  Future<void> cancelPipeline();
}
