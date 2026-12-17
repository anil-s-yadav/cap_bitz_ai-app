import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/caption_cue.dart';
import '../../../domain/entities/caption_project.dart';
import '../../../domain/entities/caption_style_config.dart';
import '../../../domain/repositories/project_repository.dart';

enum EditorToolTab { editText, styles, customize, language }

sealed class CaptionEditorEvent extends Equatable {
  const CaptionEditorEvent();

  @override
  List<Object?> get props => [];
}

final class EditorProjectLoaded extends CaptionEditorEvent {
  const EditorProjectLoaded(this.project);
  final CaptionProject project;

  @override
  List<Object?> get props => [project];
}

final class EditorPlayToggled extends CaptionEditorEvent {
  const EditorPlayToggled();
}

final class EditorPlaybackTicked extends CaptionEditorEvent {
  const EditorPlaybackTicked(this.deltaMs);
  final int deltaMs;

  @override
  List<Object?> get props => [deltaMs];
}

final class EditorSeeked extends CaptionEditorEvent {
  const EditorSeeked(this.positionMs);
  final int positionMs;

  @override
  List<Object?> get props => [positionMs];
}

final class EditorMuteToggled extends CaptionEditorEvent {
  const EditorMuteToggled();
}

final class EditorFullscreenToggled extends CaptionEditorEvent {
  const EditorFullscreenToggled();
}

final class EditorTabChanged extends CaptionEditorEvent {
  const EditorTabChanged(this.tab);
  final EditorToolTab tab;

  @override
  List<Object?> get props => [tab];
}

final class EditorCueUpdated extends CaptionEditorEvent {
  const EditorCueUpdated({
    required this.cueId,
    required this.text,
    required this.startMs,
    required this.endMs,
  });

  final String cueId;
  final String text;
  final int startMs;
  final int endMs;

  @override
  List<Object?> get props => [cueId, text, startMs, endMs];
}

final class EditorCueSplitRequested extends CaptionEditorEvent {
  const EditorCueSplitRequested(this.cueId);
  final String cueId;

  @override
  List<Object?> get props => [cueId];
}

final class EditorCueMergedWithNext extends CaptionEditorEvent {
  const EditorCueMergedWithNext(this.cueId);
  final String cueId;

  @override
  List<Object?> get props => [cueId];
}

final class EditorCueDeleted extends CaptionEditorEvent {
  const EditorCueDeleted(this.cueId);
  final String cueId;

  @override
  List<Object?> get props => [cueId];
}

final class EditorCueAdded extends CaptionEditorEvent {
  const EditorCueAdded({this.text = 'New caption cue'});
  final String text;

  @override
  List<Object?> get props => [text];
}

final class EditorStylePresetSelected extends CaptionEditorEvent {
  const EditorStylePresetSelected(this.preset);
  final CaptionPreset preset;

  @override
  List<Object?> get props => [preset];
}

final class EditorStyleConfigUpdated extends CaptionEditorEvent {
  const EditorStyleConfigUpdated(this.style);
  final CaptionStyleConfig style;

  @override
  List<Object?> get props => [style];
}

final class EditorUndoRequested extends CaptionEditorEvent {
  const EditorUndoRequested();
}

final class EditorRedoRequested extends CaptionEditorEvent {
  const EditorRedoRequested();
}

final class EditorLanguageChanged extends CaptionEditorEvent {
  const EditorLanguageChanged(this.languageCode);
  final String languageCode;

  @override
  List<Object?> get props => [languageCode];
}

final class EditorCuesTranslated extends CaptionEditorEvent {
  const EditorCuesTranslated({required this.cues, required this.languageCode});
  final List<CaptionCue> cues;
  final String languageCode;

  @override
  List<Object?> get props => [cues, languageCode];
}

class CaptionEditorState extends Equatable {
  const CaptionEditorState({
    this.project,
    this.isPlaying = false,
    this.positionMs = 0,
    this.isMuted = false,
    this.isFullscreen = false,
    this.activeTab = EditorToolTab.editText,
    this.undoStack = const [],
    this.redoStack = const [],
  });

  final CaptionProject? project;
  final bool isPlaying;
  final int positionMs;
  final bool isMuted;
  final bool isFullscreen;
  final EditorToolTab activeTab;
  final List<CaptionProject> undoStack;
  final List<CaptionProject> redoStack;

  bool get canUndo => undoStack.isNotEmpty;
  bool get canRedo => redoStack.isNotEmpty;

  CaptionCue? get activeCue {
    final p = project;
    if (p == null) return null;
    for (final cue in p.cues) {
      if (positionMs >= cue.startMs && positionMs <= cue.endMs) {
        return cue;
      }
    }
    return null;
  }

  CaptionEditorState copyWith({
    CaptionProject? project,
    bool? isPlaying,
    int? positionMs,
    bool? isMuted,
    bool? isFullscreen,
    EditorToolTab? activeTab,
    List<CaptionProject>? undoStack,
    List<CaptionProject>? redoStack,
  }) {
    return CaptionEditorState(
      project: project ?? this.project,
      isPlaying: isPlaying ?? this.isPlaying,
      positionMs: positionMs ?? this.positionMs,
      isMuted: isMuted ?? this.isMuted,
      isFullscreen: isFullscreen ?? this.isFullscreen,
      activeTab: activeTab ?? this.activeTab,
      undoStack: undoStack ?? this.undoStack,
      redoStack: redoStack ?? this.redoStack,
    );
  }

  @override
  List<Object?> get props => [
    project,
    isPlaying,
    positionMs,
    isMuted,
    isFullscreen,
    activeTab,
    undoStack,
    redoStack,
  ];
}

class CaptionEditorBloc extends Bloc<CaptionEditorEvent, CaptionEditorState> {
  CaptionEditorBloc({this._projectRepository})
    : super(const CaptionEditorState()) {
    on<EditorProjectLoaded>(_onLoaded);
    on<EditorPlayToggled>(_onPlayToggled);
    on<EditorPlaybackTicked>(_onTicked);
    on<EditorSeeked>(_onSeeked);
    on<EditorMuteToggled>(
      (e, emit) => emit(state.copyWith(isMuted: !state.isMuted)),
    );
    on<EditorFullscreenToggled>(
      (e, emit) => emit(state.copyWith(isFullscreen: !state.isFullscreen)),
    );
    on<EditorTabChanged>((e, emit) => emit(state.copyWith(activeTab: e.tab)));
    on<EditorCueUpdated>(_onCueUpdated);
    on<EditorCueSplitRequested>(_onCueSplit);
    on<EditorCueMergedWithNext>(_onCueMerged);
    on<EditorCueDeleted>(_onCueDeleted);
    on<EditorCueAdded>(_onCueAdded);
    on<EditorStylePresetSelected>(_onPresetSelected);
    on<EditorStyleConfigUpdated>(_onStyleUpdated);
    on<EditorLanguageChanged>(_onLanguageChanged);
    on<EditorCuesTranslated>(_onCuesTranslated);
    on<EditorUndoRequested>(_onUndo);
    on<EditorRedoRequested>(_onRedo);
  }

  final ProjectRepository? _projectRepository;

  void _onLoaded(EditorProjectLoaded event, Emitter<CaptionEditorState> emit) {
    final initialPos = event.project.cues.isNotEmpty
        ? (event.project.cues.first.startMs + 650).clamp(
            0,
            event.project.durationMs,
          )
        : 0;
    emit(
      CaptionEditorState(
        project: event.project,
        positionMs: initialPos,
        isPlaying: false,
      ),
    );
  }

  void _onPlayToggled(
    EditorPlayToggled event,
    Emitter<CaptionEditorState> emit,
  ) {
    final p = state.project;
    if (p == null) return;
    if (!state.isPlaying && state.positionMs >= p.durationMs) {
      emit(state.copyWith(isPlaying: true, positionMs: 0));
    } else {
      emit(state.copyWith(isPlaying: !state.isPlaying));
    }
  }

  void _onTicked(EditorPlaybackTicked event, Emitter<CaptionEditorState> emit) {
    final p = state.project;
    if (p == null || !state.isPlaying) return;
    final nextPos = state.positionMs + event.deltaMs;
    if (nextPos >= p.durationMs) {
      emit(state.copyWith(positionMs: 0));
    } else {
      emit(state.copyWith(positionMs: nextPos));
    }
  }

  void _onSeeked(EditorSeeked event, Emitter<CaptionEditorState> emit) {
    final p = state.project;
    if (p == null) return;
    emit(state.copyWith(positionMs: event.positionMs.clamp(0, p.durationMs)));
  }

  void _commitProjectMutation(
    Emitter<CaptionEditorState> emit,
    CaptionProject updated,
  ) {
    final current = state.project;
    if (current == null) return;
    final stamped = updated.copyWith(lastEdited: DateTime.now());
    final nextUndo = [...state.undoStack, current];
    if (nextUndo.length > 25) {
      nextUndo.removeAt(0);
    }
    _projectRepository?.saveProject(stamped);
    emit(
      state.copyWith(
        project: stamped,
        undoStack: nextUndo,
        redoStack: const [],
      ),
    );
  }

  void _onCueUpdated(EditorCueUpdated event, Emitter<CaptionEditorState> emit) {
    final p = state.project;
    if (p == null) return;
    final safeStart = event.startMs.clamp(0, p.durationMs - 200);
    final safeEnd = event.endMs.clamp(safeStart + 200, p.durationMs);
    final cues = [
      for (final cue in p.cues)
        if (cue.id == event.cueId)
          cue.copyWith(
            text: event.text.trim().isEmpty ? cue.text : event.text.trim(),
            startMs: safeStart,
            endMs: safeEnd,
          )
        else
          cue,
    ]..sort((a, b) => a.startMs.compareTo(b.startMs));

    _commitProjectMutation(emit, p.copyWith(cues: cues));
  }

  void _onCueSplit(
    EditorCueSplitRequested event,
    Emitter<CaptionEditorState> emit,
  ) {
    final p = state.project;
    if (p == null) return;
    final idx = p.cues.indexWhere((c) => c.id == event.cueId);
    if (idx == -1) return;

    final cue = p.cues[idx];
    final words = cue.text.trim().split(RegExp(r'\s+'));
    if (words.length < 2) return;

    final midWord = words.length ~/ 2;
    final firstText = words.sublist(0, midWord).join(' ');
    final secondText = words.sublist(midWord).join(' ');
    final midTime = cue.startMs + (cue.durationMs ~/ 2);

    final firstCue = CaptionCue(
      id: '${cue.id}_a',
      startMs: cue.startMs,
      endMs: midTime,
      text: firstText,
      words: CaptionCue.estimateWordTimings(
        text: firstText,
        startMs: cue.startMs,
        endMs: midTime,
      ),
    );
    final secondCue = CaptionCue(
      id: '${cue.id}_b',
      startMs: midTime,
      endMs: cue.endMs,
      text: secondText,
      words: CaptionCue.estimateWordTimings(
        text: secondText,
        startMs: midTime,
        endMs: cue.endMs,
      ),
    );

    final updatedCues = List<CaptionCue>.from(p.cues)
      ..replaceRange(idx, idx + 1, [firstCue, secondCue]);
    _commitProjectMutation(emit, p.copyWith(cues: updatedCues));
  }

  void _onCueMerged(
    EditorCueMergedWithNext event,
    Emitter<CaptionEditorState> emit,
  ) {
    final p = state.project;
    if (p == null) return;
    final idx = p.cues.indexWhere((c) => c.id == event.cueId);
    if (idx == -1 || idx >= p.cues.length - 1) return;

    final first = p.cues[idx];
    final second = p.cues[idx + 1];
    final mergedText = '${first.text.trim()} ${second.text.trim()}';
    final merged = CaptionCue(
      id: first.id,
      startMs: first.startMs,
      endMs: second.endMs,
      text: mergedText,
      words: CaptionCue.estimateWordTimings(
        text: mergedText,
        startMs: first.startMs,
        endMs: second.endMs,
      ),
    );

    final updatedCues = List<CaptionCue>.from(p.cues)
      ..replaceRange(idx, idx + 2, [merged]);
    _commitProjectMutation(emit, p.copyWith(cues: updatedCues));
  }

  void _onCueDeleted(EditorCueDeleted event, Emitter<CaptionEditorState> emit) {
    final p = state.project;
    if (p == null) return;
    final updatedCues = p.cues.where((c) => c.id != event.cueId).toList();
    _commitProjectMutation(emit, p.copyWith(cues: updatedCues));
  }

  void _onCueAdded(EditorCueAdded event, Emitter<CaptionEditorState> emit) {
    final p = state.project;
    if (p == null) return;
    final start = state.positionMs.clamp(0, p.durationMs - 600);
    final end = (start + 2000).clamp(start + 500, p.durationMs);
    final newCue = CaptionCue(
      id: 'cue_${DateTime.now().microsecondsSinceEpoch}',
      startMs: start,
      endMs: end,
      text: event.text,
      words: CaptionCue.estimateWordTimings(
        text: event.text,
        startMs: start,
        endMs: end,
      ),
    );
    final updatedCues = [...p.cues, newCue]
      ..sort((a, b) => a.startMs.compareTo(b.startMs));
    _commitProjectMutation(emit, p.copyWith(cues: updatedCues));
  }

  void _onPresetSelected(
    EditorStylePresetSelected event,
    Emitter<CaptionEditorState> emit,
  ) {
    final p = state.project;
    if (p == null) return;
    _commitProjectMutation(
      emit,
      p.copyWith(style: CaptionStyleConfig.forPreset(event.preset)),
    );
  }

  void _onStyleUpdated(
    EditorStyleConfigUpdated event,
    Emitter<CaptionEditorState> emit,
  ) {
    final p = state.project;
    if (p == null) return;
    _commitProjectMutation(emit, p.copyWith(style: event.style));
  }

  void _onLanguageChanged(
    EditorLanguageChanged event,
    Emitter<CaptionEditorState> emit,
  ) {
    final p = state.project;
    if (p == null) return;
    _commitProjectMutation(emit, p.copyWith(languageCode: event.languageCode));
  }

  void _onCuesTranslated(
    EditorCuesTranslated event,
    Emitter<CaptionEditorState> emit,
  ) {
    final p = state.project;
    if (p == null) return;
    _commitProjectMutation(
      emit,
      p.copyWith(cues: event.cues, languageCode: event.languageCode),
    );
  }

  void _onUndo(EditorUndoRequested event, Emitter<CaptionEditorState> emit) {
    if (!state.canUndo || state.project == null) return;
    final previous = state.undoStack.last;
    final nextUndo = List<CaptionProject>.from(state.undoStack)..removeLast();
    final nextRedo = [...state.redoStack, state.project!];
    _projectRepository?.saveProject(previous);
    emit(
      state.copyWith(
        project: previous,
        undoStack: nextUndo,
        redoStack: nextRedo,
      ),
    );
  }

  void _onRedo(EditorRedoRequested event, Emitter<CaptionEditorState> emit) {
    if (!state.canRedo || state.project == null) return;
    final next = state.redoStack.last;
    final nextRedo = List<CaptionProject>.from(state.redoStack)..removeLast();
    final nextUndo = [...state.undoStack, state.project!];
    _projectRepository?.saveProject(next);
    emit(
      state.copyWith(project: next, undoStack: nextUndo, redoStack: nextRedo),
    );
  }
}
