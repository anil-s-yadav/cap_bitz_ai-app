import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/caption_project.dart';
import '../../../domain/entities/whisper_language.dart';
import '../../../domain/repositories/export_repository.dart';

sealed class ExportEvent extends Equatable {
  const ExportEvent();

  @override
  List<Object?> get props => [];
}

final class ExportResolutionChanged extends ExportEvent {
  const ExportResolutionChanged(this.resolution);
  final ExportResolution resolution;

  @override
  List<Object?> get props => [resolution];
}

final class ExportIncludeSrtToggled extends ExportEvent {
  const ExportIncludeSrtToggled(this.includeSrt);
  final bool includeSrt;

  @override
  List<Object?> get props => [includeSrt];
}

final class StartExportRequested extends ExportEvent {
  const StartExportRequested(this.project);
  final CaptionProject project;

  @override
  List<Object?> get props => [project];
}

final class CancelExportRequested extends ExportEvent {
  const CancelExportRequested();
}

final class ResetExportRequested extends ExportEvent {
  const ResetExportRequested({this.defaultResolution = ExportResolution.p1080});
  final ExportResolution defaultResolution;

  @override
  List<Object?> get props => [defaultResolution];
}

final class _ExportUpdateReceived extends ExportEvent {
  const _ExportUpdateReceived(this.update);
  final ExportProgressUpdate update;

  @override
  List<Object?> get props => [update];
}

enum ExportStatus { ready, exporting, completed, cancelled, failure }

class ExportState extends Equatable {
  const ExportState({
    this.status = ExportStatus.ready,
    this.resolution = ExportResolution.p1080,
    this.includeSrt = true,
    this.progress = 0.0,
    this.statusLabel = 'Ready to burn styled subtitles via FFmpeg libass',
    this.outputVideoPath,
    this.outputSrtPath,
    this.errorMessage,
  });

  final ExportStatus status;
  final ExportResolution resolution;
  final bool includeSrt;
  final double progress;
  final String statusLabel;
  final String? outputVideoPath;
  final String? outputSrtPath;
  final String? errorMessage;

  ExportState copyWith({
    ExportStatus? status,
    ExportResolution? resolution,
    bool? includeSrt,
    double? progress,
    String? statusLabel,
    String? outputVideoPath,
    String? outputSrtPath,
    String? errorMessage,
  }) {
    return ExportState(
      status: status ?? this.status,
      resolution: resolution ?? this.resolution,
      includeSrt: includeSrt ?? this.includeSrt,
      progress: progress ?? this.progress,
      statusLabel: statusLabel ?? this.statusLabel,
      outputVideoPath: outputVideoPath ?? this.outputVideoPath,
      outputSrtPath: outputSrtPath ?? this.outputSrtPath,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    status,
    resolution,
    includeSrt,
    progress,
    statusLabel,
    outputVideoPath,
    outputSrtPath,
    errorMessage,
  ];
}

class ExportBloc extends Bloc<ExportEvent, ExportState> {
  ExportBloc({required this._repository}) : super(const ExportState()) {
    on<ExportResolutionChanged>(
      (e, emit) => emit(state.copyWith(resolution: e.resolution)),
    );
    on<ExportIncludeSrtToggled>(
      (e, emit) => emit(state.copyWith(includeSrt: e.includeSrt)),
    );
    on<StartExportRequested>(_onStart);
    on<CancelExportRequested>(_onCancel);
    on<ResetExportRequested>(
      (e, emit) => emit(ExportState(resolution: e.defaultResolution)),
    );
    on<_ExportUpdateReceived>(_onUpdate);
  }

  final ExportRepository _repository;
  StreamSubscription<ExportProgressUpdate>? _sub;

  Future<void> _onStart(
    StartExportRequested event,
    Emitter<ExportState> emit,
  ) async {
    await _sub?.cancel();
    emit(
      state.copyWith(
        status: ExportStatus.exporting,
        progress: 0.02,
        statusLabel: 'Starting FFmpeg export...',
      ),
    );
    _sub = _repository
        .exportProject(
          project: event.project,
          resolution: state.resolution,
          includeSrt: state.includeSrt,
        )
        .listen(
          (update) => add(_ExportUpdateReceived(update)),
          onError: (Object err) => add(const CancelExportRequested()),
        );
  }

  void _onUpdate(_ExportUpdateReceived event, Emitter<ExportState> emit) {
    final update = event.update;
    emit(
      state.copyWith(
        status: update.isCompleted
            ? ExportStatus.completed
            : ExportStatus.exporting,
        progress: update.progress,
        statusLabel: update.statusLabel,
        outputVideoPath: update.outputVideoPath,
        outputSrtPath: update.outputSrtPath,
      ),
    );
  }

  Future<void> _onCancel(
    CancelExportRequested event,
    Emitter<ExportState> emit,
  ) async {
    await _repository.cancelExport();
    await _sub?.cancel();
    _sub = null;
    emit(
      state.copyWith(
        status: ExportStatus.cancelled,
        progress: 0.0,
        statusLabel: 'Export cancelled',
      ),
    );
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
