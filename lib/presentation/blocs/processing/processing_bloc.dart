import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/caption_project.dart';
import '../../../domain/entities/caption_style_config.dart';
import '../../../domain/entities/whisper_language.dart';
import '../../../domain/repositories/project_repository.dart';
import '../../../domain/repositories/transcription_repository.dart';

sealed class ProcessingEvent extends Equatable {
  const ProcessingEvent();

  @override
  List<Object?> get props => [];
}

final class StartProcessingRequested extends ProcessingEvent {
  const StartProcessingRequested({
    required this.video,
    required this.languageCode,
    required this.density,
    required this.preset,
    required this.modelId,
  });

  final MediaVideoItem video;
  final String languageCode;
  final CaptionDensity density;
  final CaptionPreset preset;
  final String modelId;

  @override
  List<Object?> get props => [video, languageCode, density, preset, modelId];
}

final class CancelProcessingRequested extends ProcessingEvent {
  const CancelProcessingRequested();
}

final class _ProcessingProgressReceived extends ProcessingEvent {
  const _ProcessingProgressReceived(this.update);
  final ProcessingProgressUpdate update;

  @override
  List<Object?> get props => [update];
}

final class _ProcessingFailed extends ProcessingEvent {
  const _ProcessingFailed(this.message);
  final String message;

  @override
  List<Object?> get props => [message];
}

enum ProcessingStatus { idle, running, completed, cancelled, failure }

class ProcessingState extends Equatable {
  const ProcessingState({
    this.status = ProcessingStatus.idle,
    this.stage = ProcessingStage.extractingAudio,
    this.progress = 0.0,
    this.statusLine = '',
    this.generatedProject,
    this.errorMessage,
  });

  final ProcessingStatus status;
  final ProcessingStage stage;
  final double progress;
  final String statusLine;
  final CaptionProject? generatedProject;
  final String? errorMessage;

  ProcessingState copyWith({
    ProcessingStatus? status,
    ProcessingStage? stage,
    double? progress,
    String? statusLine,
    CaptionProject? generatedProject,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ProcessingState(
      status: status ?? this.status,
      stage: stage ?? this.stage,
      progress: progress ?? this.progress,
      statusLine: statusLine ?? this.statusLine,
      generatedProject: generatedProject ?? this.generatedProject,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
    status,
    stage,
    progress,
    statusLine,
    generatedProject,
    errorMessage,
  ];
}

class ProcessingBloc extends Bloc<ProcessingEvent, ProcessingState> {
  ProcessingBloc({
    required this._transcriptionRepository,
    required this._projectRepository,
  }) : super(const ProcessingState()) {
    on<StartProcessingRequested>(_onStart);
    on<CancelProcessingRequested>(_onCancel);
    on<_ProcessingProgressReceived>(_onProgress);
    on<_ProcessingFailed>(_onFailure);
  }

  final TranscriptionRepository _transcriptionRepository;
  final ProjectRepository _projectRepository;

  StreamSubscription<ProcessingProgressUpdate>? _sub;
  StartProcessingRequested? _activeRequest;

  Future<void> _onStart(
    StartProcessingRequested event,
    Emitter<ProcessingState> emit,
  ) async {
    await _sub?.cancel();
    _activeRequest = event;

    emit(
      const ProcessingState(
        status: ProcessingStatus.running,
        stage: ProcessingStage.extractingAudio,
        progress: 0.02,
        statusLine: 'Initializing AI pipeline...',
      ),
    );

    _sub = _transcriptionRepository
        .runPipeline(
          video: event.video,
          languageCode: event.languageCode,
          density: event.density,
          modelId: event.modelId,
        )
        .listen(
          (update) => add(_ProcessingProgressReceived(update)),
          onError: (Object error) => add(
            _ProcessingFailed(error.toString().replaceFirst('Bad state: ', '')),
          ),
        );
  }

  Future<void> _onProgress(
    _ProcessingProgressReceived event,
    Emitter<ProcessingState> emit,
  ) async {
    final update = event.update;
    if (update.stage == ProcessingStage.completed && _activeRequest != null) {
      final req = _activeRequest!;
      final detected = _transcriptionRepository.getLastDetectedLanguageCode();
      final resolvedLang = req.languageCode == 'auto'
          ? ((detected != null && detected.trim().isNotEmpty)
                ? detected.trim()
                : req.video.suggestedLanguageCode)
          : req.languageCode;
      final project = CaptionProject(
        id: 'proj_${DateTime.now().millisecondsSinceEpoch}',
        title: req.video.title,
        videoPath: req.video.filePath,
        durationMs: req.video.durationMs,
        width: req.video.width,
        height: req.video.height,
        languageCode: resolvedLang,
        density: req.density,
        modelId: req.modelId,
        cues: _transcriptionRepository.getLastGeneratedCues(),
        style: CaptionStyleConfig.forPreset(req.preset),
        lastEdited: DateTime.now(),
        sceneKind: req.video.sceneKind,
        headlineBanner: req.video.id == 'vid_1' ? '11,000 VOLTS' : null,
      );
      final saved = await _projectRepository.saveProject(project);
      emit(
        state.copyWith(
          status: ProcessingStatus.completed,
          stage: ProcessingStage.completed,
          progress: 1.0,
          statusLine: update.statusLine ?? 'Bitz AI captions generated!',
          generatedProject: saved,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        status: ProcessingStatus.running,
        stage: update.stage,
        progress: update.progress,
        statusLine: update.statusLine ?? update.stage.detail,
      ),
    );
  }

  Future<void> _onCancel(
    CancelProcessingRequested event,
    Emitter<ProcessingState> emit,
  ) async {
    await _transcriptionRepository.cancelPipeline();
    await _sub?.cancel();
    _sub = null;
    emit(
      state.copyWith(
        status: ProcessingStatus.cancelled,
        statusLine: 'Cancelled by user',
      ),
    );
  }

  void _onFailure(_ProcessingFailed event, Emitter<ProcessingState> emit) {
    emit(
      state.copyWith(
        status: ProcessingStatus.failure,
        errorMessage: event.message,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
