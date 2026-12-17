import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/di/injection_container.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/datasources/ad_service.dart';
import '../../domain/entities/caption_project.dart';
import '../../domain/entities/whisper_language.dart';
import '../blocs/credits/credits_bloc.dart';
import '../blocs/export/export_bloc.dart';
import 'premium_sheet.dart';
import 'srt_ass_preview_sheet.dart';

/// Bottom sheet matching CapBitz's dark elevated sheet styling for export
/// configuration, live FFmpeg burn-in progress, and gallery completion.
class ExportBottomSheet extends StatefulWidget {
  const ExportBottomSheet({
    super.key,
    required this.project,
    this.defaultResolution = ExportResolution.p1080,
  });

  final CaptionProject project;
  final ExportResolution defaultResolution;

  static Future<void> show(
    BuildContext context, {
    required CaptionProject project,
    ExportResolution defaultResolution = ExportResolution.p1080,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bottomSheet,
      builder: (_) => BlocProvider(
        create: (_) =>
            sl<ExportBloc>()
              ..add(ResetExportRequested(defaultResolution: defaultResolution)),
        child: ExportBottomSheet(
          project: project,
          defaultResolution: defaultResolution,
        ),
      ),
    );
  }

  @override
  State<ExportBottomSheet> createState() => _ExportBottomSheetState();
}

class _ExportBottomSheetState extends State<ExportBottomSheet> {
  bool _preparingExport = false;

  CaptionProject get project => widget.project;

  Future<void> _handleStartExport(BuildContext context) async {
    if (_preparingExport) return;
    setState(() => _preparingExport = true);
    try {
      final isPro = context.read<CreditsBloc>().state.isProActive;
      if (!isPro && sl.isRegistered<AdService>()) {
        await sl<AdService>().showExportInterstitialAd(isProActive: false);
      }
      if (!context.mounted) return;
      context.read<ExportBloc>().add(StartExportRequested(widget.project));
    } finally {
      if (mounted) {
        setState(() => _preparingExport = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: BlocBuilder<ExportBloc, ExportState>(
          builder: (context, state) {
            return switch (state.status) {
              ExportStatus.exporting => _buildProgressBody(context, state),
              ExportStatus.completed => _buildCompletedBody(context, state),
              ExportStatus.failure => _buildFailureBody(context, state),
              ExportStatus.ready ||
              ExportStatus.cancelled => _buildConfigBody(context, state),
            };
          },
        ),
      ),
    );
  }

  Widget _buildConfigBody(BuildContext context, ExportState state) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Export Captioned Video',
                style: AppTextStyles.sheetTitle,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: AppColors.iconMuted),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text('Output Resolution', style: AppTextStyles.bodyMedium),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final res in ExportResolution.values) ...[
              Expanded(
                child: _ResolutionTile(
                  resolution: res,
                  selected: state.resolution == res,
                  onTap: () => context.read<ExportBloc>().add(
                    ExportResolutionChanged(res),
                  ),
                ),
              ),
              if (res != ExportResolution.values.last) const SizedBox(width: 8),
            ],
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.subtitles_outlined,
                color: AppColors.goldBright,
                size: 20,
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Also Export .SRT File',
                      style: AppTextStyles.rowTitle,
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Save standalone subtitle file alongside MP4',
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),
              Switch(
                value: state.includeSrt,
                onChanged: (val) => context.read<ExportBloc>().add(
                  ExportIncludeSrtToggled(val),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.font_download_outlined,
                size: 18,
                color: AppColors.success,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'FFmpeg libass • NotoSans & Indic fonts ready',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              TextButton(
                onPressed: () =>
                    SrtAssPreviewSheet.show(context, project: project),
                child: const Text(
                  'Preview',
                  style: TextStyle(
                    color: AppColors.emeraldBright,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Builder(
          builder: (context) {
            final isPro = context.select(
              (CreditsBloc b) => b.state.isProActive,
            );
            if (isPro) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.gold.withValues(alpha: 0.32),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.campaign_outlined,
                      size: 16,
                      color: AppColors.goldBright,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Free exports show a short ad • Go Pro for ad-free HD',
                        style: AppTextStyles.caption,
                      ),
                    ),
                    TextButton(
                      onPressed: () => PremiumSheet.show(context),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text(
                        'Go Pro',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.goldBright,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        ElevatedButton(
          onPressed: _preparingExport
              ? null
              : () => _handleStartExport(context),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.emerald,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: _preparingExport
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : const Text(
                  'Export to Gallery',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
        ),
      ],
    );
  }

  Widget _buildProgressBody(BuildContext context, ExportState state) {
    final pct = (state.progress * 100).round();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 12),
        Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 78,
              height: 78,
              child: CircularProgressIndicator(
                value: state.progress,
                strokeWidth: 6,
                backgroundColor: AppColors.surfaceElevated,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppColors.emeraldBright,
                ),
              ),
            ),
            Text(
              '$pct%',
              style: AppTextStyles.screenTitle.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Text(
          'Rendering Captioned Video',
          style: AppTextStyles.sheetTitle,
        ),
        const SizedBox(height: 6),
        Text(
          state.statusLabel,
          textAlign: TextAlign.center,
          style: AppTextStyles.body,
        ),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: state.progress,
            minHeight: 7,
            backgroundColor: AppColors.surfaceElevated,
            valueColor: const AlwaysStoppedAnimation<Color>(
              AppColors.goldBright,
            ),
          ),
        ),
        const SizedBox(height: 20),
        OutlinedButton(
          onPressed: () =>
              context.read<ExportBloc>().add(const CancelExportRequested()),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.textPrimary,
            side: const BorderSide(color: AppColors.border),
            minimumSize: const Size.fromHeight(46),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text('Cancel Export'),
        ),
      ],
    );
  }

  Widget _buildCompletedBody(BuildContext context, ExportState state) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 8),
        Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: 0.16),
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.success.withValues(alpha: 0.4)),
          ),
          child: const Icon(
            Icons.check_rounded,
            color: AppColors.success,
            size: 32,
          ),
        ),
        const SizedBox(height: 14),
        const Text('Saved to Device Gallery!', style: AppTextStyles.sheetTitle),
        const SizedBox(height: 6),
        Text(
          state.outputVideoPath ?? 'Exported MP4 ready',
          textAlign: TextAlign.center,
          style: AppTextStyles.caption,
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  final videoPath = state.outputVideoPath;
                  if (videoPath == null || videoPath.isEmpty) return;
                  try {
                    await SharePlus.instance.share(
                      ShareParams(
                        files: [XFile(videoPath)],
                        text: 'Captioned with CapBitz',
                      ),
                    );
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Could not share video: $e')),
                      );
                    }
                  }
                },
                icon: const Icon(Icons.share_outlined, size: 18),
                label: const Text('Share'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.border),
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () =>
                    SrtAssPreviewSheet.show(context, project: project),
                icon: const Icon(Icons.description_outlined, size: 18),
                label: const Text('View .SRT'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.gold,
                  foregroundColor: AppColors.onAccent,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Done',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }

  Widget _buildFailureBody(BuildContext context, ExportState state) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 12),
        Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            color: AppColors.error.withValues(alpha: 0.16),
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
          ),
          child: const Icon(
            Icons.error_outline_rounded,
            color: AppColors.error,
            size: 32,
          ),
        ),
        const SizedBox(height: 14),
        const Text('Export Failed', style: AppTextStyles.sheetTitle),
        const SizedBox(height: 6),
        Text(
          state.errorMessage ?? 'Could not finish video rendering.',
          textAlign: TextAlign.center,
          style: AppTextStyles.body,
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  side: const BorderSide(color: AppColors.border),
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Close'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton(
                onPressed: () => context.read<ExportBloc>().add(
                  StartExportRequested(project),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.emerald,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Retry Export',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ResolutionTile extends StatelessWidget {
  const _ResolutionTile({
    required this.resolution,
    required this.selected,
    required this.onTap,
  });

  final ExportResolution resolution;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.emerald.withValues(alpha: 0.16)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.emerald : AppColors.border,
          ),
        ),
        child: Column(
          children: [
            Text(
              resolution.label,
              style: AppTextStyles.bodyMedium.copyWith(
                color: selected
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              resolution == ExportResolution.original
                  ? 'Source'
                  : resolution == ExportResolution.p1080
                  ? 'Reels HD'
                  : 'Fast MP4',
              style: AppTextStyles.caption,
            ),
          ],
        ),
      ),
    );
  }
}
