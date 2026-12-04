import 'package:whisper_ggml/whisper_ggml.dart';

/// Upstream metadata and local filename mapping for Whisper GGML models.
class WhisperModelSpec {
  const WhisperModelSpec({
    required this.id,
    required this.filename,
    required this.downloadUrl,
    required this.whisperModel,
    required this.minValidBytes,
    required this.requiredFreeBytes,
  });

  final String id;
  final String filename;
  final String downloadUrl;
  final WhisperModel whisperModel;
  final int minValidBytes;
  final int requiredFreeBytes;
}

/// Verified upstream HuggingFace ggerganov/whisper.cpp quantized model catalog.
abstract final class WhisperModelCatalog {
  static const String _hfBaseUrl =
      'https://huggingface.co/ggerganov/whisper.cpp/resolve/main';

  static const Map<String, WhisperModelSpec> specs = {
    'tiny-q5_0': WhisperModelSpec(
      id: 'tiny-q5_0',
      filename: 'ggml-tiny-q5_1.bin',
      downloadUrl: '$_hfBaseUrl/ggml-tiny-q5_1.bin',
      whisperModel: WhisperModel.tiny,
      minValidBytes: 25 * 1024 * 1024,
      requiredFreeBytes: 64 * 1024 * 1024,
    ),
    'base-q5_0': WhisperModelSpec(
      id: 'base-q5_0',
      filename: 'ggml-base-q5_1.bin',
      downloadUrl: '$_hfBaseUrl/ggml-base-q5_1.bin',
      whisperModel: WhisperModel.base,
      minValidBytes: 48 * 1024 * 1024,
      requiredFreeBytes: 110 * 1024 * 1024,
    ),
    'small-q5_0': WhisperModelSpec(
      id: 'small-q5_0',
      filename: 'ggml-small-q5_1.bin',
      downloadUrl: '$_hfBaseUrl/ggml-small-q5_1.bin',
      whisperModel: WhisperModel.small,
      minValidBytes: 150 * 1024 * 1024,
      requiredFreeBytes: 260 * 1024 * 1024,
    ),
    'medium-q5_0': WhisperModelSpec(
      id: 'medium-q5_0',
      filename: 'ggml-medium-q5_0.bin',
      downloadUrl: '$_hfBaseUrl/ggml-medium-q5_0.bin',
      whisperModel: WhisperModel.medium,
      minValidBytes: 450 * 1024 * 1024,
      requiredFreeBytes: 650 * 1024 * 1024,
    ),
  };

  static WhisperModelSpec? byId(String id) => specs[id];
}
