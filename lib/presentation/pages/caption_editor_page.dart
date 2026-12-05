import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:video_player/video_player.dart';

import '../../core/constants/token_cost_policy.dart';
import '../../core/constants/whisper_languages.dart';
import '../../core/di/injection_container.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/duration_formatter.dart';
import '../../domain/entities/caption_project.dart';
import '../../domain/entities/caption_style_config.dart';
import '../blocs/caption_editor/caption_editor_bloc.dart';
import '../blocs/credits/credits_bloc.dart';
import '../blocs/model_manager/model_manager_bloc.dart';
import '../blocs/processing/processing_bloc.dart';
import '../blocs/projects/projects_bloc.dart';
import '../blocs/settings/settings_bloc.dart';
import '../widgets/active_model_pill.dart';
import '../widgets/caption_overlay_renderer.dart';
import '../widgets/checkerboard_backdrop.dart';
import '../widgets/export_bottom_sheet.dart';
import '../widgets/language_picker_sheet.dart';
import '../widgets/mock_video_canvas.dart';
import '../widgets/project_thumbnail.dart';
import '../widgets/segment_edit_sheet.dart';
import '../widgets/srt_ass_preview_sheet.dart';
import '../widgets/tokens_usage_sheet.dart';
import 'model_manager_page.dart';
import 'processing_page.dart';

/// Full Caption Editor & Live Preview screen closely matching Screenshot 2.
class CaptionEditorPage extends StatefulWidget {
  const CaptionEditorPage({super.key});

  @override
  State<CaptionEditorPage> createState() => _CaptionEditorPageState();
}

class _CaptionEditorPageState extends State<CaptionEditorPage> {
  Timer? _playbackTimer;
  VideoPlayerController? _videoController;
  String? _initializedVideoPath;
  bool _videoReady = false;
  bool _draggingPositionSlider = false;
  bool _internalTickUpdating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = context.read<CaptionEditorBloc>().state;
      final proj = state.project;
      if (proj != null) {
        _ensureVideoInitialized(proj, state.isMuted, state.positionMs);
      }
    });
  }

  @override
  void dispose() {
    _playbackTimer?.cancel();
    _videoController?.dispose();
    super.dispose();
  }

  Future<void> _ensureVideoInitialized(
    CaptionProject project,
    bool isMuted,
    int positionMs,
  ) async {
    if (_initializedVideoPath == project.videoPath) return;
    _initializedVideoPath = project.videoPath;

    await _videoController?.dispose();
    _videoController = null;
    if (mounted && _videoReady) {
      setState(() => _videoReady = false);
    }

    final file = File(project.videoPath);
    if (!file.existsSync()) return;

    final controller = VideoPlayerController.file(file);
    _videoController = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(isMuted ? 0.0 : 1.0);
      await controller.seekTo(Duration(milliseconds: positionMs));
      if (mounted && _videoController == controller) {
        setState(() => _videoReady = true);
      }
    } catch (_) {
      if (mounted && _videoController == controller) {
        setState(() => _videoReady = false);
      }
    }
  }

  void _syncPlaybackTimer(bool isPlaying) {
    if (isPlaying && _playbackTimer == null) {
      _playbackTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
        if (!mounted) return;
        final ctrl = _videoController;
        if (ctrl != null && _videoReady && ctrl.value.isInitialized) {
          final realMs = ctrl.value.position.inMilliseconds;
          _internalTickUpdating = true;
          context.read<CaptionEditorBloc>().add(EditorSeeked(realMs));
        } else {
          context.read<CaptionEditorBloc>().add(const EditorPlaybackTicked(50));
        }
      });
    } else if (!isPlaying && _playbackTimer != null) {
      _playbackTimer?.cancel();
      _playbackTimer = null;
    }
  }

  void _persistAndExit(CaptionProject? project) {
    if (project != null) {
      context.read<ProjectsBloc>().add(SaveProjectRequested(project));
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CaptionEditorBloc, CaptionEditorState>(
      listener: (context, state) {
        final proj = state.project;
        if (proj != null && _initializedVideoPath != proj.videoPath) {
          _ensureVideoInitialized(proj, state.isMuted, state.positionMs);
        }

        final ctrl = _videoController;
        if (ctrl != null && _videoReady && ctrl.value.isInitialized) {
          ctrl.setVolume(state.isMuted ? 0.0 : 1.0);
          if (state.isPlaying && !ctrl.value.isPlaying) {
            ctrl.play();
          } else if (!state.isPlaying && ctrl.value.isPlaying) {
            ctrl.pause();
          }

          if (_internalTickUpdating) {
            _internalTickUpdating = false;
          } else {
            final currentCtrlMs = ctrl.value.position.inMilliseconds;
            if ((currentCtrlMs - state.positionMs).abs() > 140) {
              ctrl.seekTo(Duration(milliseconds: state.positionMs));
            }
          }
        }
        _syncPlaybackTimer(state.isPlaying);
      },
      builder: (context, state) {
        final project = state.project;
        if (project == null) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(child: CircularProgressIndicator()),
          );
        }

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _persistAndExit(project);
          },
          child: Scaffold(
            backgroundColor: AppColors.background,
            body: SafeArea(
              child: Column(
                children: [
                  _buildTopBar(context, project),
                  Expanded(
                    flex: state.isFullscreen ? 8 : 5,
                    child: _buildVideoPreviewViewport(context, state, project),
                  ),
                  _buildPlaybackTransportRow(context, state, project),
                  _buildTimelineTrackSection(context, state, project),
                  if (!state.isFullscreen)
                    Expanded(
                      flex: 4,
                      child: _buildContextualInspector(context, state, project),
                    ),
                  _buildBottomToolBar(context, state.activeTab),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTopBar(BuildContext context, CaptionProject project) {
    return Container(
      color: AppColors.background,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          IconButton(
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: Colors.white,
              size: 19,
            ),
            onPressed: () => _persistAndExit(project),
          ),
          IconButton(
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
            icon: const Icon(
              Icons.help_outline_rounded,
              color: AppColors.textSecondary,
              size: 20,
            ),
            tooltip: 'Editor Tips',
            onPressed: () => _showTipsDialog(context),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: ActiveModelPill(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ModelManagerPage(),
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
            tooltip: 'Preview .SRT / .ASS',
            icon: const Icon(
              Icons.description_outlined,
              color: Colors.white,
              size: 21,
            ),
            onPressed: () => SrtAssPreviewSheet.show(context, project: project),
          ),
          const SizedBox(width: 4),
          ElevatedButton(
            onPressed: () {
              context.read<ProjectsBloc>().add(SaveProjectRequested(project));
              final defaultRes = context
                  .read<SettingsBloc>()
                  .state
                  .defaultResolution;
              ExportBottomSheet.show(
                context,
                project: project,
                defaultResolution: defaultRes,
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.emerald,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              'Export',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoPreviewViewport(
    BuildContext context,
    CaptionEditorState state,
    CaptionProject project,
  ) {
    return GestureDetector(
      onTap: () =>
          context.read<CaptionEditorBloc>().add(const EditorPlayToggled()),
      child: Stack(
        alignment: Alignment.center,
        children: [
          const CheckerboardBackdrop(),
          AspectRatio(
            aspectRatio: project.isPortrait ? 9 / 16 : 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (_videoController != null &&
                    _videoReady &&
                    _videoController!.value.isInitialized)
                  FittedBox(
                    fit: BoxFit.cover,
                    clipBehavior: Clip.hardEdge,
                    child: SizedBox(
                      width: _videoController!.value.size.width > 0
                          ? _videoController!.value.size.width
                          : project.width.toDouble(),
                      height: _videoController!.value.size.height > 0
                          ? _videoController!.value.size.height
                          : project.height.toDouble(),
                      child: VideoPlayer(_videoController!),
                    ),
                  )
                else
                  MockVideoCanvas(
                    sceneKind: project.sceneKind,
                    positionMs: state.positionMs,
                    headlineBanner: project.headlineBanner,
                  ),
                CaptionOverlayRenderer(
                  cue: state.activeCue,
                  positionMs: state.positionMs,
                  style: project.style,
                  showSafeZoneGuides: _draggingPositionSlider,
                ),
                if (state.isMuted)
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.volume_off_rounded,
                            size: 13,
                            color: AppColors.error,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Muted',
                            style: TextStyle(fontSize: 10, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaybackTransportRow(
    BuildContext context,
    CaptionEditorState state,
    CaptionProject project,
  ) {
    final posText = DurationFormatter.formatMmSs(state.positionMs);
    final totalText = DurationFormatter.formatMmSs(project.durationMs);

    return Container(
      color: AppColors.background,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: RichText(
                  text: TextSpan(
                    style: AppTextStyles.tabularTimestamp,
                    children: [
                      TextSpan(text: posText),
                      TextSpan(
                        text: '/$totalText',
                        style: const TextStyle(color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
            padding: EdgeInsets.zero,
            onPressed: () => context.read<CaptionEditorBloc>().add(
              const EditorPlayToggled(),
            ),
            icon: Icon(
              state.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  tooltip: 'Undo',
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 36,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: state.canUndo
                      ? () => context.read<CaptionEditorBloc>().add(
                          const EditorUndoRequested(),
                        )
                      : null,
                  icon: Icon(
                    Icons.undo_rounded,
                    size: 19,
                    color: state.canUndo
                        ? AppColors.textPrimary
                        : AppColors.textMuted.withValues(alpha: 0.45),
                  ),
                ),
                IconButton(
                  tooltip: 'Redo',
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 36,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: state.canRedo
                      ? () => context.read<CaptionEditorBloc>().add(
                          const EditorRedoRequested(),
                        )
                      : null,
                  icon: Icon(
                    Icons.redo_rounded,
                    size: 19,
                    color: state.canRedo
                        ? AppColors.textPrimary
                        : AppColors.textMuted.withValues(alpha: 0.45),
                  ),
                ),
                IconButton(
                  tooltip: 'Toggle Fullscreen Preview',
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 36,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: () => context.read<CaptionEditorBloc>().add(
                    const EditorFullscreenToggled(),
                  ),
                  icon: Icon(
                    state.isFullscreen
                        ? Icons.close_fullscreen_rounded
                        : Icons.open_in_full_rounded,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineTrackSection(
    BuildContext context,
    CaptionEditorState state,
    CaptionProject project,
  ) {
    final progress = project.durationMs == 0
        ? 0.0
        : (state.positionMs / project.durationMs).clamp(0.0, 1.0);

    return Container(
      color: AppColors.background,
      padding: const EdgeInsets.fromLTRB(10, 2, 12, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          GestureDetector(
            onTap: () => context.read<CaptionEditorBloc>().add(
              const EditorMuteToggled(),
            ),
            child: SizedBox(
              width: 54,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    state.isMuted
                        ? Icons.volume_off_rounded
                        : Icons.volume_up_rounded,
                    color: state.isMuted ? AppColors.error : Colors.white,
                    size: 19,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    state.isMuted ? 'Muted' : 'Turn off',
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final trackWidth = constraints.maxWidth;
                void seekAtX(double dx) {
                  final ratio = (dx / trackWidth).clamp(0.0, 1.0);
                  context.read<CaptionEditorBloc>().add(
                    EditorSeeked((ratio * project.durationMs).round()),
                  );
                }

                return GestureDetector(
                  onTapDown: (d) => seekAtX(d.localPosition.dx),
                  onHorizontalDragUpdate: (d) => seekAtX(d.localPosition.dx),
                  child: SizedBox(
                    height: 76,
                    child: Stack(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Time ruler markers
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                for (var i = 0; i <= 4; i++)
                                  Text(
                                    DurationFormatter.formatMmSs(
                                      (project.durationMs * i / 4).round(),
                                    ),
                                    style: const TextStyle(
                                      fontSize: 9.5,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            // Video frame strip
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: SizedBox(
                                height: 28,
                                child: Row(
                                  children: [
                                    for (var i = 0; i < 8; i++)
                                      Expanded(
                                        child: ProjectThumbnail(
                                          sceneKind: project.sceneKind,
                                          thumbnailPath: project.thumbnailPath,
                                          compact: true,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 5),
                            // Caption block track
                            Container(
                              height: 24,
                              decoration: BoxDecoration(
                                color: AppColors.surfaceElevated,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Stack(
                                children: [
                                  for (final cue in project.cues)
                                    Positioned(
                                      left:
                                          (cue.startMs /
                                              project.durationMs.clamp(
                                                1,
                                                9999999,
                                              )) *
                                          trackWidth,
                                      width:
                                          ((cue.durationMs /
                                                      project.durationMs.clamp(
                                                        1,
                                                        9999999,
                                                      )) *
                                                  trackWidth)
                                              .clamp(16.0, trackWidth),
                                      top: 2,
                                      bottom: 2,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                        ),
                                        alignment: Alignment.centerLeft,
                                        decoration: BoxDecoration(
                                          color: state.activeCue?.id == cue.id
                                              ? AppColors.emerald
                                              : AppColors.segmentedActive,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                          border: Border.all(
                                            color: state.activeCue?.id == cue.id
                                                ? AppColors.goldBright
                                                : AppColors.border,
                                            width: 0.8,
                                          ),
                                        ),
                                        child: Text(
                                          cue.text,
                                          maxLines: 1,
                                          overflow: TextOverflow.clip,
                                          style: const TextStyle(
                                            fontSize: 9,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        // White playhead needle
                        Positioned(
                          left: (progress * trackWidth).clamp(
                            0.0,
                            trackWidth - 2,
                          ),
                          top: 10,
                          bottom: 0,
                          child: Container(
                            width: 2,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(1),
                              boxShadow: const [
                                BoxShadow(color: Colors.black54, blurRadius: 4),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContextualInspector(
    BuildContext context,
    CaptionEditorState state,
    CaptionProject project,
  ) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.bottomSheet,
        border: Border(top: BorderSide(color: AppColors.borderSubtle)),
      ),
      child: switch (state.activeTab) {
        EditorToolTab.editText => _buildEditTextPanel(context, state, project),
        EditorToolTab.styles => _buildStylesPanel(context, project),
        EditorToolTab.customize => _buildCustomizePanel(context, project),
        EditorToolTab.language => _buildLanguagePanel(context, project),
      },
    );
  }

  Widget _buildEditTextPanel(
    BuildContext context,
    CaptionEditorState state,
    CaptionProject project,
  ) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Caption Segments (${project.cues.length})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: () => context.read<CaptionEditorBloc>().add(
                  const EditorCueAdded(),
                ),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Add cue'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.goldBright,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 10),
            itemCount: project.cues.length,
            separatorBuilder: (_, _) => const SizedBox(height: 6),
            itemBuilder: (context, index) {
              final cue = project.cues[index];
              final isActive = state.activeCue?.id == cue.id;
              return InkWell(
                onTap: () {
                  context.read<CaptionEditorBloc>().add(
                    EditorSeeked(cue.startMs + 100),
                  );
                  SegmentEditSheet.show(
                    context,
                    cue: cue,
                    maxDurationMs: project.durationMs,
                    canMergeNext: index < project.cues.length - 1,
                    onSave: (text, startMs, endMs) {
                      context.read<CaptionEditorBloc>().add(
                        EditorCueUpdated(
                          cueId: cue.id,
                          text: text,
                          startMs: startMs,
                          endMs: endMs,
                        ),
                      );
                    },
                    onSplit: () => context.read<CaptionEditorBloc>().add(
                      EditorCueSplitRequested(cue.id),
                    ),
                    onMergeNext: () => context.read<CaptionEditorBloc>().add(
                      EditorCueMergedWithNext(cue.id),
                    ),
                    onDelete: () => context.read<CaptionEditorBloc>().add(
                      EditorCueDeleted(cue.id),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isActive
                        ? AppColors.emerald.withValues(alpha: 0.16)
                        : AppColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isActive
                          ? AppColors.emerald
                          : AppColors.borderSubtle,
                    ),
                  ),
                  child: Row(
                    children: [
                      Text(
                        DurationFormatter.formatMmSs(cue.startMs),
                        style: AppTextStyles.tabularTimestamp.copyWith(
                          color: isActive
                              ? AppColors.goldBright
                              : AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          cue.text,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.rowTitle.copyWith(fontSize: 14),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.edit_outlined,
                        size: 16,
                        color: AppColors.iconMuted,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStylesPanel(BuildContext context, CaptionProject project) {
    final cue = project.cues.firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Text(
            'Creator Animation Presets',
            style: AppTextStyles.sectionTitle,
          ),
        ),
        Expanded(
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            itemCount: CaptionPreset.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final preset = CaptionPreset.values[index];
              final selected = project.style.preset == preset;
              final presetStyle = CaptionStyleConfig.forPreset(preset);

              return GestureDetector(
                onTap: () => context.read<CaptionEditorBloc>().add(
                  EditorStylePresetSelected(preset),
                ),
                child: Container(
                  width: 132,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected ? AppColors.goldBright : AppColors.border,
                      width: selected ? 1.8 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(11),
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              MockVideoCanvas(
                                sceneKind: project.sceneKind,
                                compact: true,
                              ),
                              if (cue != null)
                                CaptionOverlayRenderer(
                                  cue: cue,
                                  positionMs: cue.startMs + 450,
                                  style: presetStyle,
                                  scaleFactor: 0.48,
                                ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                        child: Text(
                          preset.displayName,
                          style: AppTextStyles.caption.copyWith(
                            color: selected
                                ? AppColors.goldBright
                                : AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCustomizePanel(BuildContext context, CaptionProject project) {
    final style = project.style;
    const textSwatches = [
      Colors.white,
      AppColors.goldBright,
      AppColors.emeraldBright,
      AppColors.redBright,
      Color(0xFF9EFF6E),
    ];
    const highlightSwatches = [
      AppColors.goldBright,
      AppColors.emeraldBright,
      AppColors.redBright,
      AppColors.gold,
      Colors.white,
    ];

    void updateStyle(CaptionStyleConfig next) =>
        context.read<CaptionEditorBloc>().add(EditorStyleConfigUpdated(next));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      children: [
        _SliderRow(
          label: 'Font Size',
          valueLabel: '${style.fontSize.round()} px',
          value: style.fontSize,
          min: 14,
          max: 36,
          onChanged: (v) => updateStyle(style.copyWith(fontSize: v)),
        ),
        _SliderRow(
          label: 'Vertical Safe Position',
          valueLabel: style.verticalPosition < 0.35
              ? 'Top'
              : style.verticalPosition > 0.65
              ? 'Bottom'
              : 'Center',
          value: style.verticalPosition,
          min: 0.14,
          max: 0.86,
          onChangeStart: (_) => setState(() => _draggingPositionSlider = true),
          onChangeEnd: (_) => setState(() => _draggingPositionSlider = false),
          onChanged: (v) => updateStyle(style.copyWith(verticalPosition: v)),
        ),
        _SliderRow(
          label: 'Pill Opacity',
          valueLabel: '${(style.backgroundOpacity * 100).round()}%',
          value: style.backgroundOpacity,
          min: 0.0,
          max: 0.95,
          onChanged: (v) => updateStyle(style.copyWith(backgroundOpacity: v)),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            const Text('Text Color', style: AppTextStyles.caption),
            const Spacer(),
            for (final c in textSwatches)
              _ColorDot(
                color: c,
                selected: style.textColor.toARGB32() == c.toARGB32(),
                onTap: () => updateStyle(style.copyWith(textColor: c)),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Text('Active Highlight', style: AppTextStyles.caption),
            const Spacer(),
            for (final c in highlightSwatches)
              _ColorDot(
                color: c,
                selected: style.highlightColor.toARGB32() == c.toARGB32(),
                onTap: () => updateStyle(style.copyWith(highlightColor: c)),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _ToggleChip(
              label: 'Outline',
              selected: style.hasOutline,
              onTap: () =>
                  updateStyle(style.copyWith(hasOutline: !style.hasOutline)),
            ),
            const SizedBox(width: 8),
            _ToggleChip(
              label: 'Shadow',
              selected: style.hasShadow,
              onTap: () =>
                  updateStyle(style.copyWith(hasShadow: !style.hasShadow)),
            ),
            const SizedBox(width: 8),
            _ToggleChip(
              label: 'UPPERCASE',
              selected: style.isUppercase,
              onTap: () =>
                  updateStyle(style.copyWith(isUppercase: !style.isUppercase)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLanguagePanel(BuildContext context, CaptionProject project) {
    final lang = WhisperLanguages.byCode(project.languageCode);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.translate_rounded,
                  color: AppColors.emeraldBright,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${lang.name} (${lang.nativeName})',
                        style: AppTextStyles.rowTitle,
                      ),
                      Text(
                        '${project.density.displayName} • ${project.modelId}',
                        style: AppTextStyles.caption,
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final picked = await LanguagePickerSheet.show(
                      context,
                      selectedCode: project.languageCode,
                    );
                    if (picked != null && context.mounted) {
                      context.read<CaptionEditorBloc>().add(
                        EditorLanguageChanged(picked),
                      );
                      final hasLocalVideo = File(
                        project.videoPath,
                      ).existsSync();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Language updated to ${WhisperLanguages.byCode(picked).name}',
                          ),
                          action: hasLocalVideo
                              ? SnackBarAction(
                                  label: 'Re-transcribe',
                                  onPressed: () => _retranscribeWithLanguage(
                                    context,
                                    project,
                                    picked,
                                  ),
                                )
                              : null,
                        ),
                      );
                    }
                  },
                  child: const Text(
                    'Change',
                    style: TextStyle(color: AppColors.goldBright),
                  ),
                ),
              ],
            ),
          ),
          if (File(project.videoPath).existsSync()) ...[
            const SizedBox(height: 10),
            BlocBuilder<CreditsBloc, CreditsState>(
              builder: (context, creditsState) {
                final regenCost = TokenCostPolicy.tokensForDurationMs(
                  project.durationMs,
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => _retranscribeWithLanguage(
                        context,
                        project,
                        project.languageCode,
                      ),
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(
                        creditsState.isProSubscribed
                            ? 'Re-transcribe Audio in ${lang.name} (Unlimited)'
                            : 'Re-transcribe Audio in ${lang.name} ($regenCost Tokens)',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.emerald,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    if (!creditsState.isProSubscribed) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Regenerating uses $regenCost tokens (${TokenCostPolicy.bucketLabelForDurationMs(project.durationMs)}) • ${creditsState.credits} left',
                        style: AppTextStyles.caption,
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => SrtAssPreviewSheet.show(context, project: project),
            icon: const Icon(Icons.code_rounded, size: 18),
            label: const Text('Inspect Generated .SRT & .ASS Scripts'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              side: const BorderSide(color: AppColors.border),
              minimumSize: const Size.fromHeight(44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _retranscribeWithLanguage(
    BuildContext context,
    CaptionProject project,
    String languageCode,
  ) async {
    final videoFile = File(project.videoPath);
    if (!videoFile.existsSync()) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Original video file could not be found on device.'),
          ),
        );
      return;
    }

    final creditsBloc = context.read<CreditsBloc>();
    final regenCost = TokenCostPolicy.tokensForDurationMs(project.durationMs);
    if (!creditsBloc.state.isProSubscribed) {
      if (creditsBloc.state.credits < regenCost) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                'Need $regenCost tokens to regenerate (${creditsBloc.state.credits} left). Watch an ad (+5) or Buy Premium!',
              ),
            ),
          );
        TokensUsageSheet.show(
          context,
          requiredTokens: regenCost,
          videoDurationMs: project.durationMs,
        );
        return;
      }
      creditsBloc.add(SpendCreditsRequested(regenCost));
    }

    await _videoController?.pause();
    if (!context.mounted) return;
    final activeModelId =
        context.read<ModelManagerBloc>().state.activeModelId ?? project.modelId;
    final mediaItem = MediaVideoItem(
      id: 're_${project.id}',
      title: project.title,
      filePath: project.videoPath,
      durationMs: project.durationMs,
      width: project.width,
      height: project.height,
      sceneKind: project.sceneKind,
      suggestedLanguageCode: languageCode,
      hasAudioTrack: true,
      thumbnailPath: project.thumbnailPath,
    );
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider(
          create: (_) => sl<ProcessingBloc>()
            ..add(
              StartProcessingRequested(
                video: mediaItem,
                languageCode: languageCode,
                density: project.density,
                preset: project.style.preset,
                modelId: activeModelId,
              ),
            ),
          child: ProcessingPage(
            chargedTokens: creditsBloc.state.isProSubscribed ? 0 : regenCost,
          ),
        ),
      ),
    );
  }

  Widget _buildBottomToolBar(BuildContext context, EditorToolTab activeTab) {
    final items = [
      (EditorToolTab.editText, Icons.subtitles_outlined, 'Edit Text'),
      (EditorToolTab.styles, Icons.auto_awesome_outlined, 'Styles'),
      (EditorToolTab.customize, Icons.tune_rounded, 'Customize'),
      (EditorToolTab.language, Icons.translate_rounded, 'Language'),
    ];

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.borderSubtle)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          for (final item in items)
            Expanded(
              child: InkWell(
                onTap: () => context.read<CaptionEditorBloc>().add(
                  EditorTabChanged(item.$1),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      item.$2,
                      size: 21,
                      color: activeTab == item.$1
                          ? AppColors.emeraldBright
                          : AppColors.textSecondary,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.$3,
                      style: AppTextStyles.navLabel.copyWith(
                        color: activeTab == item.$1
                            ? AppColors.textPrimary
                            : AppColors.textMuted,
                        fontWeight: activeTab == item.$1
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showTipsDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text(
          'Caption Editor Controls',
          style: AppTextStyles.sheetTitle,
        ),
        content: const Text(
          '• Tap the video canvas to Play / Pause.\n'
          '• Drag across the timeline strip to scrub frame-by-frame.\n'
          '• Tap any segment in Edit Text to fix typos, split, merge, or nudge timings.\n'
          '• Use Undo / Redo anytime before exporting.',
          style: AppTextStyles.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text(
              'Got it',
              style: TextStyle(color: AppColors.emeraldBright),
            ),
          ),
        ],
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.onChangeStart,
    this.onChangeEnd,
  });

  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeStart;
  final ValueChanged<double>? onChangeEnd;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: AppTextStyles.caption),
            Text(
              valueLabel,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.emeraldBright,
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          onChangeStart: onChangeStart,
          onChangeEnd: onChangeEnd,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(left: 8),
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? AppColors.emeraldBright : AppColors.border,
            width: selected ? 2.4 : 1,
          ),
        ),
      ),
    );
  }
}

class _ToggleChip extends StatelessWidget {
  const _ToggleChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? AppColors.emeraldBright.withValues(alpha: 0.16)
                : AppColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppColors.emeraldBright : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: selected
                  ? AppColors.emeraldBright
                  : AppColors.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
