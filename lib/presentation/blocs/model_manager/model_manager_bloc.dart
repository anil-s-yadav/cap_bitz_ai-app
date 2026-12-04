import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/ai_model_info.dart';
import '../../../domain/repositories/model_repository.dart';

sealed class ModelManagerEvent extends Equatable {
  const ModelManagerEvent();

  @override
  List<Object?> get props => [];
}

final class LoadModelsRequested extends ModelManagerEvent {
  const LoadModelsRequested();
}

final class DownloadModelRequested extends ModelManagerEvent {
  const DownloadModelRequested(this.modelId);
  final String modelId;

  @override
  List<Object?> get props => [modelId];
}

final class CancelModelDownloadRequested extends ModelManagerEvent {
  const CancelModelDownloadRequested(this.modelId);
  final String modelId;

  @override
  List<Object?> get props => [modelId];
}

final class ActivateModelRequested extends ModelManagerEvent {
  const ActivateModelRequested(this.modelId);
  final String modelId;

  @override
  List<Object?> get props => [modelId];
}

final class DeleteModelRequested extends ModelManagerEvent {
  const DeleteModelRequested(this.modelId);
  final String modelId;

  @override
  List<Object?> get props => [modelId];
}

final class _ModelDownloadSnapshotReceived extends ModelManagerEvent {
  const _ModelDownloadSnapshotReceived(this.model);
  final AiModelInfo model;

  @override
  List<Object?> get props => [model];
}

class ModelManagerState extends Equatable {
  const ModelManagerState({
    this.models = const [],
    this.activeModelId,
    this.availableStorageGb = 0.0,
    this.isLoading = false,
    this.errorMessage,
  });

  final List<AiModelInfo> models;
  final String? activeModelId;
  final double availableStorageGb;
  final bool isLoading;
  final String? errorMessage;

  AiModelInfo? get activeModel {
    if (activeModelId == null) return null;
    for (final model in models) {
      if (model.id == activeModelId) return model;
    }
    return null;
  }

  bool get hasAnyDownloadedModel => models.any((m) => m.isDownloaded);

  ModelManagerState copyWith({
    List<AiModelInfo>? models,
    String? activeModelId,
    bool clearActiveModel = false,
    double? availableStorageGb,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ModelManagerState(
      models: models ?? this.models,
      activeModelId: clearActiveModel
          ? null
          : (activeModelId ?? this.activeModelId),
      availableStorageGb: availableStorageGb ?? this.availableStorageGb,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
    models,
    activeModelId,
    availableStorageGb,
    isLoading,
    errorMessage,
  ];
}

class ModelManagerBloc extends Bloc<ModelManagerEvent, ModelManagerState> {
  ModelManagerBloc({required this._repository})
    : super(const ModelManagerState(isLoading: true)) {
    on<LoadModelsRequested>(_onLoad);
    on<DownloadModelRequested>(_onDownload);
    on<CancelModelDownloadRequested>(_onCancelDownload);
    on<ActivateModelRequested>(_onActivate);
    on<DeleteModelRequested>(_onDelete);
    on<_ModelDownloadSnapshotReceived>(_onSnapshot);
  }

  final ModelRepository _repository;
  final Map<String, StreamSubscription<AiModelInfo>> _downloadSubs = {};

  Future<void> _onLoad(
    LoadModelsRequested event,
    Emitter<ModelManagerState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, clearError: true));
    final models = await _repository.getModels();
    final activeId = await _repository.getActiveModelId();
    final storageGb = await _repository.getAvailableStorageGb();
    emit(
      state.copyWith(
        models: models,
        activeModelId: activeId,
        clearActiveModel: activeId == null,
        availableStorageGb: storageGb,
        isLoading: false,
      ),
    );
  }

  Future<void> _onDownload(
    DownloadModelRequested event,
    Emitter<ModelManagerState> emit,
  ) async {
    await _downloadSubs[event.modelId]?.cancel();
    _downloadSubs[event.modelId] = _repository
        .downloadModel(event.modelId)
        .listen(
          (snapshot) => add(_ModelDownloadSnapshotReceived(snapshot)),
          onError: (Object err) {
            add(const LoadModelsRequested());
          },
        );
  }

  Future<void> _onSnapshot(
    _ModelDownloadSnapshotReceived event,
    Emitter<ModelManagerState> emit,
  ) async {
    final updated = [
      for (final m in state.models)
        if (m.id == event.model.id) event.model else m,
    ];
    final activeId = (event.model.isDownloaded || state.activeModelId == null)
        ? await _repository.getActiveModelId()
        : state.activeModelId;
    emit(
      state.copyWith(
        models: updated,
        activeModelId: activeId,
        clearActiveModel: activeId == null,
      ),
    );
  }

  Future<void> _onCancelDownload(
    CancelModelDownloadRequested event,
    Emitter<ModelManagerState> emit,
  ) async {
    await _repository.cancelDownload(event.modelId);
    await _downloadSubs[event.modelId]?.cancel();
    _downloadSubs.remove(event.modelId);
    final models = await _repository.getModels();
    emit(state.copyWith(models: models));
  }

  Future<void> _onActivate(
    ActivateModelRequested event,
    Emitter<ModelManagerState> emit,
  ) async {
    try {
      await _repository.setActiveModelId(event.modelId);
      emit(state.copyWith(activeModelId: event.modelId, clearError: true));
    } catch (e) {
      emit(state.copyWith(errorMessage: e.toString()));
    }
  }

  Future<void> _onDelete(
    DeleteModelRequested event,
    Emitter<ModelManagerState> emit,
  ) async {
    await _downloadSubs[event.modelId]?.cancel();
    await _repository.deleteModel(event.modelId);
    final models = await _repository.getModels();
    final activeId = await _repository.getActiveModelId();
    emit(
      state.copyWith(
        models: models,
        activeModelId: activeId,
        clearActiveModel: activeId == null,
      ),
    );
  }

  @override
  Future<void> close() async {
    for (final sub in _downloadSubs.values) {
      await sub.cancel();
    }
    return super.close();
  }
}
