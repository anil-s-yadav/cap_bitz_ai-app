import 'dart:async';

import '../../core/constants/app_constants.dart';
import '../../domain/entities/ai_model_info.dart';
import '../../domain/repositories/model_repository.dart';
import '../datasources/mock_seed_data.dart';

class MockModelRepository implements ModelRepository {
  MockModelRepository()
    : _models = List<AiModelInfo>.from(MockSeedData.initialModels());

  final List<AiModelInfo> _models;
  String? _activeModelId = 'base-q5_0';
  final Set<String> _cancelledIds = <String>{};

  @override
  Future<List<AiModelInfo>> getModels() async => List.unmodifiable(_models);

  @override
  Future<String?> getActiveModelId() async => _activeModelId;

  @override
  Future<void> setActiveModelId(String modelId) async {
    final model = _models.firstWhere((m) => m.id == modelId);
    if (!model.isDownloaded) {
      throw StateError('Download ${model.fileName} before activating.');
    }
    _activeModelId = modelId;
  }

  @override
  Future<double> getAvailableStorageGb() async =>
      AppConstants.mockAvailableStorageGb;

  @override
  Stream<AiModelInfo> downloadModel(String modelId) async* {
    _cancelledIds.remove(modelId);
    final idx = _models.indexWhere((m) => m.id == modelId);
    if (idx == -1) {
      throw ArgumentError('Unknown model: $modelId');
    }

    final target = _models[idx];
    final availableBytes = AppConstants.mockAvailableStorageGb * 1024;
    if (availableBytes < target.sizeMb * 2) {
      final failed = target.copyWith(
        status: AiModelDownloadStatus.failed,
        errorMessage: 'Not enough free device storage.',
      );
      _models[idx] = failed;
      yield failed;
      return;
    }

    const totalSteps = 20;
    for (var step = 1; step <= totalSteps; step++) {
      if (_cancelledIds.contains(modelId)) {
        final reset = target.copyWith(
          status: AiModelDownloadStatus.notDownloaded,
          progress: 0,
          downloadedMb: 0,
          clearError: true,
        );
        _models[idx] = reset;
        yield reset;
        return;
      }

      await Future<void>.delayed(const Duration(milliseconds: 95));
      if (_cancelledIds.contains(modelId)) {
        final reset = target.copyWith(
          status: AiModelDownloadStatus.notDownloaded,
          progress: 0,
          downloadedMb: 0,
          clearError: true,
        );
        _models[idx] = reset;
        yield reset;
        return;
      }

      final progress = step / totalSteps;
      final downloaded = step == totalSteps
          ? target.copyWith(
              status: AiModelDownloadStatus.downloaded,
              progress: 1.0,
              downloadedMb: target.sizeMb,
              localPath: '/local/models/${target.fileName}',
              clearError: true,
            )
          : target.copyWith(
              status: AiModelDownloadStatus.downloading,
              progress: progress,
              downloadedMb: target.sizeMb * progress,
              clearError: true,
            );
      _models[idx] = downloaded;
      yield downloaded;
    }

    _activeModelId ??= modelId;
  }

  @override
  Future<void> cancelDownload(String modelId) async {
    _cancelledIds.add(modelId);
  }

  @override
  Future<void> deleteModel(String modelId) async {
    final idx = _models.indexWhere((m) => m.id == modelId);
    if (idx == -1) return;
    _models[idx] = _models[idx].copyWith(
      status: AiModelDownloadStatus.notDownloaded,
      progress: 0,
      downloadedMb: 0,
      clearError: true,
    );
    if (_activeModelId == modelId) {
      final nextDownloaded = _models.where((m) => m.isDownloaded).firstOrNull;
      _activeModelId = nextDownloaded?.id;
    }
  }
}
