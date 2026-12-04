import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;

import '../../domain/entities/ai_model_info.dart';
import '../../domain/repositories/model_repository.dart';
import '../datasources/app_preferences.dart';
import '../datasources/device_storage_service.dart';
import '../datasources/mock_seed_data.dart';
import '../datasources/whisper_model_catalog.dart';

/// Manages real Whisper GGML model `.bin` downloads, disk verification,
/// cancellation, deletion, and active model persistence.
class LocalModelRepository implements ModelRepository {
  LocalModelRepository({
    required this._prefs,
    required this._storageService,
    Dio? dio,
  }) : _dio = dio ?? Dio();

  final AppPreferences _prefs;
  final DeviceStorageService _storageService;
  final Dio _dio;

  final Map<String, CancelToken> _cancelTokens = {};
  final Map<String, AiModelInfo> _activeDownloads = {};
  final Map<String, String> _failedErrors = {};

  Future<String?> getModelFilePath(String modelId) async {
    final spec = WhisperModelCatalog.byId(modelId);
    if (spec == null) return null;
    final dir = await _storageService.getModelsDirectory();
    final file = File(p.join(dir.path, spec.filename));
    if (await _isValidModelFile(file, spec.minValidBytes)) {
      return file.path;
    }
    return null;
  }

  Future<bool> _isValidModelFile(File file, int minBytes) async {
    if (!await file.exists()) return false;
    final size = await file.length();
    return size >= minBytes;
  }

  @override
  Future<List<AiModelInfo>> getModels() async {
    final modelsDir = await _storageService.getModelsDirectory();
    final seeds = MockSeedData.initialModels();
    final resolved = <AiModelInfo>[];

    for (final seed in seeds) {
      final active = _activeDownloads[seed.id];
      if (active != null) {
        resolved.add(active);
        continue;
      }

      final spec = WhisperModelCatalog.byId(seed.id);
      if (spec != null) {
        final binFile = File(p.join(modelsDir.path, spec.filename));
        if (await _isValidModelFile(binFile, spec.minValidBytes)) {
          final sizeBytes = await binFile.length();
          resolved.add(
            seed.copyWith(
              status: AiModelDownloadStatus.downloaded,
              progress: 1.0,
              downloadedMb: sizeBytes / (1000 * 1000),
              localPath: binFile.path,
              clearError: true,
            ),
          );
          continue;
        }
      }

      final failedMessage = _failedErrors[seed.id];
      resolved.add(
        seed.copyWith(
          status: failedMessage != null
              ? AiModelDownloadStatus.failed
              : AiModelDownloadStatus.notDownloaded,
          progress: 0.0,
          downloadedMb: 0.0,
          errorMessage: failedMessage,
          clearError: failedMessage == null,
        ),
      );
    }

    return resolved;
  }

  @override
  Future<String?> getActiveModelId() async {
    final savedId = _prefs.activeModelId;
    final models = await getModels();
    if (savedId != null &&
        models.any((m) => m.id == savedId && m.isDownloaded)) {
      return savedId;
    }
    for (final model in models) {
      if (model.isDownloaded) {
        await _prefs.setActiveModelId(model.id);
        return model.id;
      }
    }
    if (savedId != null) {
      await _prefs.setActiveModelId(null);
    }
    return null;
  }

  @override
  Future<void> setActiveModelId(String modelId) async {
    final path = await getModelFilePath(modelId);
    if (path == null) {
      throw StateError('Please download this speech model before activating.');
    }
    await _prefs.setActiveModelId(modelId);
  }

  @override
  Stream<AiModelInfo> downloadModel(String modelId) {
    final controller = StreamController<AiModelInfo>();
    () async {
      final seeds = MockSeedData.initialModels();
      AiModelInfo? base;
      for (final m in seeds) {
        if (m.id == modelId) {
          base = m;
          break;
        }
      }
      final spec = WhisperModelCatalog.byId(modelId);
      if (base == null || spec == null) {
        _failedErrors[modelId] = 'Unknown speech model "$modelId".';
        await controller.close();
        return;
      }

      _failedErrors.remove(modelId);
      final modelsDir = await _storageService.getModelsDirectory();
      final finalFile = File(p.join(modelsDir.path, spec.filename));
      final partFile = File(p.join(modelsDir.path, '${spec.filename}.part'));

      if (await _isValidModelFile(finalFile, spec.minValidBytes)) {
        final sizeBytes = await finalFile.length();
        final done = base.copyWith(
          status: AiModelDownloadStatus.downloaded,
          progress: 1.0,
          downloadedMb: sizeBytes / (1000 * 1000),
          localPath: finalFile.path,
          clearError: true,
        );
        _activeDownloads.remove(modelId);
        if (await getActiveModelId() == null) {
          await _prefs.setActiveModelId(modelId);
        }
        controller.add(done);
        await controller.close();
        return;
      }

      final availableBytes = await _storageService.getAvailableStorageBytes();
      if (availableBytes != null && availableBytes < spec.requiredFreeBytes) {
        final needMb = (spec.requiredFreeBytes / (1024 * 1024)).ceil();
        const errTitle = 'Not enough free storage';
        final errDetail = '$errTitle. Need at least $needMb MB free.';
        _failedErrors[modelId] = errDetail;
        controller.add(
          base.copyWith(
            status: AiModelDownloadStatus.failed,
            progress: 0.0,
            downloadedMb: 0.0,
            errorMessage: errDetail,
          ),
        );
        await controller.close();
        return;
      }

      if (await partFile.exists()) {
        await partFile.delete();
      }

      final cancelToken = CancelToken();
      _cancelTokens[modelId] = cancelToken;

      var lastEmittedPct = -1;
      final starting = base.copyWith(
        status: AiModelDownloadStatus.downloading,
        progress: 0.0,
        downloadedMb: 0.0,
        clearError: true,
      );
      _activeDownloads[modelId] = starting;
      controller.add(starting);

      try {
        await _dio.download(
          spec.downloadUrl,
          partFile.path,
          cancelToken: cancelToken,
          deleteOnError: true,
          options: Options(
            receiveTimeout: const Duration(minutes: 15),
            sendTimeout: const Duration(seconds: 30),
            followRedirects: true,
          ),
          onReceiveProgress: (received, total) {
            final expectedTotal = total > 0
                ? total
                : (base!.sizeMb * 1000 * 1000);
            final fraction = (received / expectedTotal).clamp(0.0, 0.99);
            final pct = (fraction * 100).floor();
            if (pct != lastEmittedPct && !controller.isClosed) {
              lastEmittedPct = pct;
              final snapshot = base!.copyWith(
                status: AiModelDownloadStatus.downloading,
                progress: fraction,
                downloadedMb: received / (1000 * 1000),
                clearError: true,
              );
              _activeDownloads[modelId] = snapshot;
              controller.add(snapshot);
            }
          },
        );

        if (!await _isValidModelFile(partFile, spec.minValidBytes)) {
          if (await partFile.exists()) await partFile.delete();
          throw StateError(
            'Downloaded file is incomplete. Please retry on a stable connection.',
          );
        }

        if (await finalFile.exists()) {
          await finalFile.delete();
        }
        await partFile.rename(finalFile.path);
        final finalBytes = await finalFile.length();

        _cancelTokens.remove(modelId);
        _activeDownloads.remove(modelId);
        _failedErrors.remove(modelId);

        if (await getActiveModelId() == null) {
          await _prefs.setActiveModelId(modelId);
        }

        if (!controller.isClosed) {
          controller.add(
            base.copyWith(
              status: AiModelDownloadStatus.downloaded,
              progress: 1.0,
              downloadedMb: finalBytes / (1000 * 1000),
              localPath: finalFile.path,
              clearError: true,
            ),
          );
        }
      } on DioException catch (e) {
        _cancelTokens.remove(modelId);
        _activeDownloads.remove(modelId);
        if (await partFile.exists()) {
          await partFile.delete();
        }
        if (CancelToken.isCancel(e)) {
          _failedErrors.remove(modelId);
          if (!controller.isClosed) {
            controller.add(
              base.copyWith(
                status: AiModelDownloadStatus.notDownloaded,
                progress: 0.0,
                downloadedMb: 0.0,
                clearError: true,
              ),
            );
          }
        } else {
          final msg =
              e.message ?? 'Download failed. Check internet connection.';
          _failedErrors[modelId] = msg;
          if (!controller.isClosed) {
            controller.add(
              base.copyWith(
                status: AiModelDownloadStatus.failed,
                progress: 0.0,
                downloadedMb: 0.0,
                errorMessage: msg,
              ),
            );
          }
        }
      } catch (e) {
        _cancelTokens.remove(modelId);
        _activeDownloads.remove(modelId);
        if (await partFile.exists()) {
          await partFile.delete();
        }
        final msg = e.toString().replaceFirst('Bad state: ', '');
        _failedErrors[modelId] = msg;
        if (!controller.isClosed) {
          controller.add(
            base.copyWith(
              status: AiModelDownloadStatus.failed,
              progress: 0.0,
              downloadedMb: 0.0,
              errorMessage: msg,
            ),
          );
        }
      } finally {
        await controller.close();
      }
    }();
    return controller.stream;
  }

  @override
  Future<void> cancelDownload(String modelId) async {
    final token = _cancelTokens.remove(modelId);
    _activeDownloads.remove(modelId);
    _failedErrors.remove(modelId);
    if (token != null && !token.isCancelled) {
      token.cancel('Download cancelled by user');
    }
    final spec = WhisperModelCatalog.byId(modelId);
    if (spec != null) {
      final dir = await _storageService.getModelsDirectory();
      final partFile = File(p.join(dir.path, '${spec.filename}.part'));
      if (await partFile.exists()) {
        await partFile.delete();
      }
    }
  }

  @override
  Future<void> deleteModel(String modelId) async {
    await cancelDownload(modelId);
    final spec = WhisperModelCatalog.byId(modelId);
    if (spec != null) {
      final dir = await _storageService.getModelsDirectory();
      final file = File(p.join(dir.path, spec.filename));
      if (await file.exists()) {
        await file.delete();
      }
    }
    if (_prefs.activeModelId == modelId) {
      await _prefs.setActiveModelId(null);
      await getActiveModelId();
    }
  }

  @override
  Future<double> getAvailableStorageGb() =>
      _storageService.getAvailableStorageGb(fallback: 0.0);
}
