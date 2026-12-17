import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/constants/token_cost_policy.dart';
import '../../core/constants/whisper_languages.dart';
import '../../core/di/injection_container.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/duration_formatter.dart';
import '../../domain/entities/caption_style_config.dart';
import '../blocs/credits/credits_bloc.dart';
import '../blocs/import_config/import_config_bloc.dart';
import '../blocs/processing/processing_bloc.dart';
import '../widgets/checkerboard_backdrop.dart';
import '../widgets/language_picker_sheet.dart';
import '../widgets/notifications_sheet.dart';
import '../widgets/premium_sheet.dart';
import '../widgets/real_video_preview.dart';
import '../widgets/tokens_usage_sheet.dart';
import '../widgets/top_bar_right_actions.dart';
import 'processing_page.dart';

/// Video preview + AI Captions configuration bottom sheet matching Screenshot 6.
class TranscriptionConfigPage extends StatefulWidget {
  const TranscriptionConfigPage({super.key});

  @override
  State<TranscriptionConfigPage> createState() =>
      _TranscriptionConfigPageState();
}

class _TranscriptionConfigPageState extends State<TranscriptionConfigPage> {
  bool _previewPlaying = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: BlocBuilder<ImportConfigBloc, ImportConfigState>(
        builder: (context, configState) {
          final video = configState.selectedVideo;
          if (video == null) {
            return const Center(child: Text('No video selected'));
          }
          final lang = WhisperLanguages.byCode(configState.languageCode);

          return SafeArea(
            child: Column(
              children: [
                _buildTopBar(context),
                Expanded(
                  flex: 5,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const CheckerboardBackdrop(),
                      AspectRatio(
                        aspectRatio: video.isPortrait ? 9 / 16 : 16 / 9,
                        child: GestureDetector(
                          onTap: () => setState(
                            () => _previewPlaying = !_previewPlaying,
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              RealVideoPreview(
                                videoPath: video.filePath,
                                sceneKind: video.sceneKind,
                                thumbnailPath: video.thumbnailPath,
                                isPlaying: _previewPlaying,
                              ),
                              Center(
                                child: Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.45),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    _previewPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 32,
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 10,
                                bottom: 10,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${DurationFormatter.formatMmSs(video.durationMs)} • ${video.resolutionLabel}',
                                    style: AppTextStyles.caption.copyWith(
                                      color: Colors.white,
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
                ),
                Expanded(
                  flex: 6,
                  child: Container(
                    decoration: const BoxDecoration(
                      color: AppColors.bottomSheet,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(20),
                      ),
                      border: Border(top: BorderSide(color: AppColors.border)),
                    ),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 14, 10, 6),
                          child: Row(
                            children: [
                              const SizedBox(width: 36),
                              const Expanded(
                                child: Text(
                                  'Bitz AI Captions',
                                  textAlign: TextAlign.center,
                                  style: AppTextStyles.sheetTitle,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.close,
                                  color: AppColors.textPrimary,
                                ),
                                onPressed: () => Navigator.of(context).pop(),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: ListView(
                            padding: EdgeInsets.zero,
                            children: [
                              _ConfigRow(
                                label: 'Subtitle Language',
                                valueText: lang.code == 'auto'
                                    ? 'Auto-Detect'
                                    : '${lang.name} • ${lang.nativeName}',
                                onTap: () async {
                                  final picked = await LanguagePickerSheet.show(
                                    context,
                                    selectedCode: configState.languageCode,
                                  );
                                  if (picked != null && context.mounted) {
                                    context.read<ImportConfigBloc>().add(
                                      LanguageSelected(picked),
                                    );
                                  }
                                },
                              ),
                              const Divider(
                                height: 1,
                                color: AppColors.divider,
                              ),
                              _ConfigRow(
                                label: 'Caption Density',
                                valueText: configState.density.shortLabel,
                                badgeIcon: Icons.bolt_rounded,
                                onTap: () =>
                                    _showDensitySheet(context, configState),
                              ),
                              const Divider(
                                height: 1,
                                color: AppColors.divider,
                              ),
                              _ConfigRow(
                                label: 'Preset options',
                                valueText: configState.preset.displayName,
                                onTap: () =>
                                    _showPresetSheet(context, configState),
                              ),
                              /* Phase 1 uses automatic studio Cloud ASR — hide local GGML picker:
                                  _ConfigRow(
                                    label: 'AI Speech Model', ...
                                  ),
                              */
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                          child: BlocConsumer<CreditsBloc, CreditsState>(
                            listenWhen: (prev, curr) =>
                                prev.statusMessage != curr.statusMessage &&
                                curr.statusMessage != null,
                            listener: (context, creditsState) {
                              final msg = creditsState.statusMessage;
                              if (msg == null || !context.mounted) return;
                              ScaffoldMessenger.maybeOf(context)
                                ?..hideCurrentSnackBar()
                                ..showSnackBar(SnackBar(content: Text(msg)));
                            },
                            builder: (context, creditsState) {
                              final tokenCost =
                                  TokenCostPolicy.tokensForDurationMs(
                                    video.durationMs,
                                  );
                              return Row(
                                children: [
                                  if (!creditsState.isProActive) ...[
                                    Expanded(
                                      child: InkWell(
                                        onTap:
                                            creditsState.isWatchingAd ||
                                                creditsState
                                                        .remainingAdsToday <=
                                                    0
                                            ? null
                                            : () {
                                                context.read<CreditsBloc>().add(
                                                  const ClaimBonusAdCreditsRequested(),
                                                );
                                              },
                                        borderRadius: BorderRadius.circular(12),
                                        child: Container(
                                          height: 54,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.surfaceElevated,
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color: AppColors.border,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              if (creditsState.isWatchingAd)
                                                const SizedBox(
                                                  width: 16,
                                                  height: 16,
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                        color: AppColors.gold,
                                                      ),
                                                )
                                              else
                                                const Icon(
                                                  Icons.ondemand_video_rounded,
                                                  color: AppColors.gold,
                                                  size: 18,
                                                ),
                                              const SizedBox(width: 6),
                                              Flexible(
                                                child: Column(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      creditsState.remainingAdsToday <=
                                                              0
                                                          ? 'AD LIMIT'
                                                          : 'WATCH AD',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 10.5,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                    Text(
                                                      creditsState.remainingAdsToday <=
                                                              0
                                                          ? '0 left today'
                                                          : '+${TokenCostPolicy.watchAdRewardTokens} Tokens',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 10,
                                                        color: AppColors
                                                            .goldBright,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                  ],
                                  Expanded(
                                    flex: 2,
                                    child: InkWell(
                                      onTap: () => _startGeneration(
                                        context,
                                        configState,
                                        creditsState,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                      child: Container(
                                        height: 54,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.emeraldBright,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            const Icon(
                                              Icons.auto_awesome_rounded,
                                              color: AppColors.onAccent,
                                              size: 19,
                                            ),
                                            const SizedBox(width: 8),
                                            Flexible(
                                              child: Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  const Text(
                                                    'Generate Captions',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 13.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: AppColors.onAccent,
                                                    ),
                                                  ),
                                                  Text(
                                                    creditsState.isProActive
                                                        ? 'Pro Unlimited'
                                                        : '$tokenCost Tokens • ${creditsState.credits} left',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 10.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: AppColors.onAccent,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Container(
      color: AppColors.background,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        children: [
          Tooltip(
            message: 'Back',
            child: InkWell(
              onTap: () => Navigator.of(context).pop(),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.surfacePill,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.border),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: Colors.white,
                  size: 17,
                ),
              ),
            ),
          ),
          const Spacer(),
          BlocBuilder<CreditsBloc, CreditsState>(
            builder: (context, creditsState) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!creditsState.isProActive) ...[
                    TokensPill(onTap: () => TokensUsageSheet.show(context)),
                    const SizedBox(width: 6),
                  ],
                  TopBarRightActions(
                    onNotificationsTap: () => NotificationsSheet.show(context),
                    onPremiumTap: () => PremiumSheet.show(context),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  void _startGeneration(
    BuildContext context,
    ImportConfigState configState,
    CreditsState creditsState,
  ) {
    final video = configState.selectedVideo!;
    final tokenCost = TokenCostPolicy.tokensForDurationMs(video.durationMs);
    if (!creditsState.isProActive) {
      if (creditsState.credits < tokenCost) {
        ScaffoldMessenger.maybeOf(context)
          ?..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                'Need $tokenCost tokens (${creditsState.credits} left). Watch an ad (+${TokenCostPolicy.watchAdRewardTokens}) or go Pro!',
              ),
            ),
          );
        TokensUsageSheet.show(
          context,
          requiredTokens: tokenCost,
          videoDurationMs: video.durationMs,
        );
        return;
      }
      context.read<CreditsBloc>().add(SpendCreditsRequested(tokenCost));
    }

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider(
          create: (_) => sl<ProcessingBloc>()
            ..add(
              StartProcessingRequested(
                video: video,
                languageCode: configState.languageCode,
                density: configState.density,
                preset: configState.preset,
                modelId: 'cloud-gemini-3.5',
              ),
            ),
          child: ProcessingPage(
            chargedTokens: creditsState.isProActive ? 0 : tokenCost,
          ),
        ),
      ),
    );
  }

  Future<void> _showDensitySheet(
    BuildContext context,
    ImportConfigState state,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.bottomSheet,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Caption Density', style: AppTextStyles.sheetTitle),
              const SizedBox(height: 12),
              for (final d in CaptionDensity.values)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(d.displayName, style: AppTextStyles.rowTitle),
                  subtitle: Text(
                    d == CaptionDensity.shortFormReels
                        ? 'Best for Reels, Shorts & TikTok hooks'
                        : 'Full sentence/phrase blocks for long-form video',
                    style: AppTextStyles.caption,
                  ),
                  trailing: state.density == d
                      ? const Icon(
                          Icons.check_circle,
                          color: AppColors.emeraldBright,
                        )
                      : null,
                  onTap: () {
                    context.read<ImportConfigBloc>().add(DensitySelected(d));
                    Navigator.of(sheetCtx).pop();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  // Preserved for optional local model hints:
  // bool _isIndicLanguage(String code) => ...

  Future<void> _showPresetSheet(
    BuildContext context,
    ImportConfigState state,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.bottomSheet,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Style Preset', style: AppTextStyles.sheetTitle),
              const SizedBox(height: 12),
              for (final preset in CaptionPreset.values)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    preset.displayName,
                    style: AppTextStyles.rowTitle,
                  ),
                  subtitle: Text(preset.subtitle, style: AppTextStyles.caption),
                  trailing: state.preset == preset
                      ? const Icon(
                          Icons.check_circle,
                          color: AppColors.emeraldBright,
                        )
                      : null,
                  onTap: () {
                    context.read<ImportConfigBloc>().add(
                      PresetSelected(preset),
                    );
                    Navigator.of(sheetCtx).pop();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConfigRow extends StatelessWidget {
  const _ConfigRow({
    required this.label,
    required this.valueText,
    required this.onTap,
    this.badgeIcon,
  });

  final String label;
  final String valueText;
  final VoidCallback onTap;
  final IconData? badgeIcon;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.rowTitle,
                    ),
                  ),
                  if (badgeIcon != null) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Icon(
                        badgeIcon,
                        size: 12,
                        color: AppColors.goldBright,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              flex: 2,
              child: Text(
                valueText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: AppTextStyles.body.copyWith(color: AppColors.textMuted),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textPrimary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
