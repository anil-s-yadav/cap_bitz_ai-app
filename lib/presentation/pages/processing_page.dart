import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/di/injection_container.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../domain/entities/caption_project.dart';
import '../../domain/entities/whisper_language.dart';
import '../blocs/caption_editor/caption_editor_bloc.dart';
import '../blocs/credits/credits_bloc.dart';
import '../blocs/processing/processing_bloc.dart';
import '../blocs/projects/projects_bloc.dart';
import '../widgets/ad_banner_strip.dart';
import '../widgets/mock_video_canvas.dart';
import 'caption_editor_page.dart';

/// Atmospheric dark gradient AI-processing pipeline screen with automatic
/// token refund protection if transcription is cancelled or stops on error.
class ProcessingPage extends StatefulWidget {
  const ProcessingPage({super.key, this.chargedTokens = 0});

  final int chargedTokens;

  @override
  State<ProcessingPage> createState() => _ProcessingPageState();
}

class _ProcessingPageState extends State<ProcessingPage> {
  bool _refundHandled = false;

  void _refundIfNeeded(BuildContext context, {String? reasonMessage}) {
    if (_refundHandled || widget.chargedTokens <= 0) return;
    _refundHandled = true;
    context.read<CreditsBloc>().add(
      RefundCreditsRequested(widget.chargedTokens),
    );
    if (reasonMessage != null) {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(reasonMessage)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProcessingBloc, ProcessingState>(
      listener: (context, state) {
        if (state.status == ProcessingStatus.completed &&
            state.generatedProject != null) {
          context.read<ProjectsBloc>().add(const LoadProjectsRequested());
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => BlocProvider(
                create: (_) =>
                    sl<CaptionEditorBloc>()
                      ..add(EditorProjectLoaded(state.generatedProject!)),
                child: const CaptionEditorPage(),
              ),
            ),
          );
        } else if (state.status == ProcessingStatus.cancelled) {
          _refundIfNeeded(
            context,
            reasonMessage:
                'Cancelled — ${widget.chargedTokens} tokens refunded to your wallet.',
          );
          Navigator.of(context).pop();
        } else if (state.status == ProcessingStatus.failure) {
          _refundIfNeeded(context);
        }
      },
      builder: (context, state) {
        final pct = (state.progress * 100).round();

        return PopScope(
          canPop: state.status == ProcessingStatus.failure,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && state.status == ProcessingStatus.running) {
              context.read<ProcessingBloc>().add(
                const CancelProcessingRequested(),
              );
            }
          },
          child: Scaffold(
            backgroundColor: AppColors.background,
            body: Container(
              decoration: const BoxDecoration(
                gradient: AppColors.heroDarkBackdrop,
              ),
              child: SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.white),
                            onPressed: () => context.read<ProcessingBloc>().add(
                              const CancelProcessingRequested(),
                            ),
                          ),
                          // Phase 1 Cloud ASR pill replaces local model/token pill:
                          // Flexible(child: ActiveModelPill(onTap: () {})),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfacePill,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                Icon(
                                  Icons.cloud_done_outlined,
                                  size: 14,
                                  color: AppColors.emeraldBright,
                                ),
                                SizedBox(width: 5),
                                Text(
                                  'Bitz AI',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Expanded(
                            child: Text(
                              'Bitz AI Captions',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: AppTextStyles.screenTitle,
                            ),
                          ),
                          const SizedBox(width: 24),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.segmentedTrack,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.segmentedActive,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.memory_rounded,
                                      size: 16,
                                      color: AppColors.emeraldBright,
                                    ),
                                    SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        'Bitz AI Engine',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 10,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.hd_outlined,
                                      size: 16,
                                      color: AppColors.textMuted,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        'High Accuracy',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.bodyMedium
                                            .copyWith(
                                              color: AppColors.textMuted,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (state.status == ProcessingStatus.failure)
                      _buildErrorCard(context, state)
                    else ...[
                      _buildFannedShowcase(pct),
                      const SizedBox(height: 22),
                      Text(state.stage.title, style: AppTextStyles.heroTitle),
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Text(
                          state.statusLine.isNotEmpty
                              ? state.statusLine
                              : state.stage.detail,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.body,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          children: [
                            _PipelineStepRow(
                              stepNumber: 1,
                              title: ProcessingStage.extractingAudio.title,
                              subtitle: 'FFmpeg 16kHz mono PCM WAV',
                              isDone:
                                  state.stage.index >
                                  ProcessingStage.extractingAudio.index,
                              isActive:
                                  state.stage ==
                                  ProcessingStage.extractingAudio,
                            ),
                            const SizedBox(height: 10),
                            _PipelineStepRow(
                              stepNumber: 2,
                              title: ProcessingStage.transcribingLocally.title,
                              subtitle: 'Bitz AI Engine • Word Timestamps',
                              isDone:
                                  state.stage.index >
                                  ProcessingStage.transcribingLocally.index,
                              isActive:
                                  state.stage ==
                                  ProcessingStage.transcribingLocally,
                            ),
                            const SizedBox(height: 10),
                            _PipelineStepRow(
                              stepNumber: 3,
                              title: ProcessingStage.preparingCaptions.title,
                              subtitle: 'Cue segmentation & word timings',
                              isDone: state.stage == ProcessingStage.completed,
                              isActive:
                                  state.stage ==
                                  ProcessingStage.preparingCaptions,
                            ),
                          ],
                        ),
                      ),
                    ],
                    const Spacer(),
                    const Center(
                      child: AdBannerStrip(margin: EdgeInsets.only(bottom: 6)),
                    ),
                    if (state.status != ProcessingStatus.failure)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                        child: InkWell(
                          onTap: () => context.read<ProcessingBloc>().add(
                            const CancelProcessingRequested(),
                          ),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfacePill,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppColors.red,
                                width: 1.3,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceElevated,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: const Icon(
                                    Icons.close_rounded,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Cancel transcription ($pct%)',
                                    style: AppTextStyles.rowTitle.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                Text(
                                  'Stop',
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    color: AppColors.redBright,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFannedShowcase(int pct) {
    return SizedBox(
      width: 220,
      height: 164,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.rotate(
            angle: -0.09,
            child: Transform.translate(
              offset: const Offset(-46, 6),
              child: _FannedCard(sceneKind: MockSceneKind.techPodcast),
            ),
          ),
          Transform.rotate(
            angle: 0.09,
            child: Transform.translate(
              offset: const Offset(46, 6),
              child: _FannedCard(sceneKind: MockSceneKind.streetVlog),
            ),
          ),
          Container(
            width: 108,
            height: 152,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.78),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.emerald.withValues(alpha: 0.35),
                  blurRadius: 24,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12.5),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const MockVideoCanvas(
                    sceneKind: MockSceneKind.stormyPowerline,
                    compact: true,
                  ),
                  Center(
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.58),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.goldBright,
                          width: 1.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '$pct%',
                        style: AppTextStyles.tabularTimestamp.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.goldBright,
                        ),
                      ),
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

  Widget _buildErrorCard(BuildContext context, ProcessingState state) {
    final msg = state.errorMessage ?? 'Unable to process this video.';
    final isAudioMissing =
        msg.toLowerCase().contains('audio track') ||
        msg.toLowerCase().contains('empty');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.5)),
        ),
        child: Column(
          children: [
            Icon(
              isAudioMissing
                  ? Icons.volume_off_rounded
                  : Icons.error_outline_rounded,
              color: AppColors.error,
              size: 38,
            ),
            const SizedBox(height: 12),
            Text(
              isAudioMissing
                  ? 'Audio Stream Missing'
                  : 'AI Transcription Stopped',
              style: AppTextStyles.sheetTitle,
            ),
            const SizedBox(height: 6),
            Text(msg, textAlign: TextAlign.center, style: AppTextStyles.body),
            if (widget.chargedTokens > 0) ...[
              const SizedBox(height: 8),
              Text(
                'Your ${widget.chargedTokens} tokens were refunded automatically.',
                textAlign: TextAlign.center,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.emeraldBright,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.emerald,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                isAudioMissing ? 'Choose Another Video' : 'Go Back & Retry',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FannedCard extends StatelessWidget {
  const _FannedCard({required this.sceneKind});

  final MockSceneKind sceneKind;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 90,
      height: 130,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.55),
          width: 1.2,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: MockVideoCanvas(sceneKind: sceneKind, compact: true),
      ),
    );
  }
}

class _PipelineStepRow extends StatelessWidget {
  const _PipelineStepRow({
    required this.stepNumber,
    required this.title,
    required this.subtitle,
    required this.isDone,
    required this.isActive,
  });

  final int stepNumber;
  final String title;
  final String subtitle;
  final bool isDone;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isActive ? AppColors.surfaceElevated : AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isActive ? AppColors.emeraldBright : AppColors.borderSubtle,
        ),
      ),
      child: Row(
        children: [
          if (isDone)
            const Icon(
              Icons.check_circle_rounded,
              color: AppColors.success,
              size: 20,
            )
          else if (isActive)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: AppColors.emeraldBright,
              ),
            )
          else
            Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                '$stepNumber',
                style: AppTextStyles.caption.copyWith(fontSize: 10),
              ),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.rowTitle.copyWith(
                    color: isActive || isDone
                        ? AppColors.textPrimary
                        : AppColors.textMuted,
                  ),
                ),
                Text(subtitle, style: AppTextStyles.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
