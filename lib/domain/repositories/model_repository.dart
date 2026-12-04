import '../entities/ai_model_info.dart';

abstract interface class ModelRepository {
  Future<List<AiModelInfo>> getModels();
  Future<String?> getActiveModelId();
  Future<void> setActiveModelId(String modelId);
  Future<double> getAvailableStorageGb();

  /// Streams download snapshots for [modelId]. Supports cancellation via [cancelDownload].
  Stream<AiModelInfo> downloadModel(String modelId);
  Future<void> cancelDownload(String modelId);
  Future<void> deleteModel(String modelId);
}
