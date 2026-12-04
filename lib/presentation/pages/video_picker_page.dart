import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/di/injection_container.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/duration_formatter.dart';
import '../../data/repositories/media_picker_service.dart';
import '../../domain/entities/caption_style_config.dart';
import '../../domain/entities/media_video_item.dart';
import '../blocs/import_config/import_config_bloc.dart';
import '../blocs/projects/projects_bloc.dart';
import '../blocs/settings/settings_bloc.dart';
import '../widgets/project_thumbnail.dart';
import '../widgets/real_video_preview.dart';
import 'transcription_config_page.dart';

/// 3-column media video picker closely matching Screenshot 4.
class VideoPickerPage extends StatelessWidget {
  const VideoPickerPage({
    super.key,
    this.initialPreset,
    this.initialDensity,
    this.initialLanguageCode,
  });

  final CaptionPreset? initialPreset;
  final CaptionDensity? initialDensity;
  final String? initialLanguageCode;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<ImportConfigBloc>(),
      child: _VideoPickerView(
        initialPreset: initialPreset,
        initialDensity: initialDensity,
        initialLanguageCode: initialLanguageCode,
      ),
    );
  }
}

class _VideoPickerView extends StatefulWidget {
  const _VideoPickerView({
    this.initialPreset,
    this.initialDensity,
    this.initialLanguageCode,
  });

  final CaptionPreset? initialPreset;
  final CaptionDensity? initialDensity;
  final String? initialLanguageCode;

  @override
  State<_VideoPickerView> createState() => _VideoPickerViewState();
}

class _VideoPickerViewState extends State<_VideoPickerView> {
  bool _picking = false;

  Future<void> _pickMedia(MediaPickSource source) async {
    if (_picking) return;
    if (!sl.isRegistered<MediaPickerService>()) {
      final first = context
          .read<ProjectsBloc>()
          .state
          .galleryVideos
          .firstOrNull;
      if (first != null) {
        context.read<ImportConfigBloc>().add(VideoSelected(first));
      }
      return;
    }

    setState(() => _picking = true);
    try {
      final defaultLang = context
          .read<SettingsBloc>()
          .state
          .defaultLanguageCode;
      final outcome = await sl<MediaPickerService>().pickVideo(
        source: source,
        suggestedLanguageCode: defaultLang,
      );
      if (!mounted) return;

      if (outcome.item != null) {
        context.read<ProjectsBloc>().add(const LoadProjectsRequested());
        context.read<ImportConfigBloc>().add(VideoSelected(outcome.item!));
        return;
      }

      if (outcome.permanentlyDenied) {
        await showDialog<void>(
          context: context,
          builder: (dialogCtx) => AlertDialog(
            title: const Text(
              'Permission Required',
              style: AppTextStyles.sheetTitle,
            ),
            content: Text(
              outcome.errorMessage ??
                  'Please grant Photos & Videos access in App Settings to import videos.',
              style: AppTextStyles.body,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(dialogCtx).pop();
                  openAppSettings();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.emerald,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Open Settings'),
              ),
            ],
          ),
        );
      } else if (outcome.errorMessage != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(outcome.errorMessage!)));
      }
    } finally {
      if (mounted) {
        setState(() => _picking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: BlocBuilder<ProjectsBloc, ProjectsState>(
          builder: (context, projectsState) {
            return BlocBuilder<ImportConfigBloc, ImportConfigState>(
              builder: (context, importState) {
                final videos = _filterVideos(
                  projectsState.galleryVideos,
                  importState.galleryTab,
                );
                final selected = importState.selectedVideo;

                return Column(
                  children: [
                    _buildTopBar(context),
                    _buildImportSourceRow(),
                    _buildFilterTabs(context, importState.galleryTab),
                    const Divider(height: 1, color: AppColors.divider),
                    Expanded(
                      child: videos.isEmpty
                          ? _buildEmptyGalleryState()
                          : GridView.builder(
                              padding: const EdgeInsets.all(2.5),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 3,
                                    mainAxisSpacing: 2.5,
                                    crossAxisSpacing: 2.5,
                                    childAspectRatio: 0.78,
                                  ),
                              itemCount: videos.length,
                              itemBuilder: (context, index) {
                                final video = videos[index];
                                final isSelected = selected?.id == video.id;
                                return _MediaGridTile(
                                  video: video,
                                  selected: isSelected,
                                  onTap: () => context
                                      .read<ImportConfigBloc>()
                                      .add(VideoSelected(video)),
                                  onPreviewTap: () =>
                                      _showQuickPreview(context, video),
                                );
                              },
                            ),
                    ),
                    _buildBottomBar(context, selected),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildImportSourceRow() {
    if (!sl.isRegistered<MediaPickerService>()) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: ElevatedButton.icon(
              onPressed: _picking
                  ? null
                  : () => _pickMedia(MediaPickSource.gallery),
              icon: _picking
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.photo_library_rounded, size: 18),
              label: const Text('Pick from Gallery'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.emerald,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _picking
                  ? null
                  : () => _pickMedia(MediaPickSource.files),
              icon: const Icon(Icons.folder_open_rounded, size: 18),
              label: const Text('Browse Files'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
                side: const BorderSide(color: AppColors.border),
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyGalleryState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.border),
              ),
              child: const Icon(
                Icons.video_call_rounded,
                size: 32,
                color: AppColors.emeraldBright,
              ),
            ),
            const SizedBox(height: 14),
            const Text('Import Your Video', style: AppTextStyles.sheetTitle),
            const SizedBox(height: 6),
            const Text(
              'Select a reel, vlog, or clip from your Gallery or Files to generate synchronized captions.',
              textAlign: TextAlign.center,
              style: AppTextStyles.body,
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _picking
                  ? null
                  : () => _pickMedia(MediaPickSource.gallery),
              icon: const Icon(Icons.add_circle_outline_rounded, size: 19),
              label: const Text('Choose Video'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.emerald,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<MediaVideoItem> _filterVideos(
    List<MediaVideoItem> all,
    GalleryFilterTab tab,
  ) {
    return switch (tab) {
      GalleryFilterTab.all => all,
      GalleryFilterTab.reels => all.where((v) => v.isPortrait).toList(),
      GalleryFilterTab.landscape => all.where((v) => !v.isPortrait).toList(),
    };
  }

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(
              'Cancel',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: AppColors.textPrimary,
                  size: 20,
                ),
                SizedBox(width: 4),
                Text('All Videos', style: AppTextStyles.sheetTitle),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Import from Files',
            icon: const Icon(
              Icons.folder_open_rounded,
              color: AppColors.textSecondary,
              size: 21,
            ),
            onPressed: () => _pickMedia(MediaPickSource.files),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterTabs(BuildContext context, GalleryFilterTab activeTab) {
    return Row(
      children: [
        for (final tab in GalleryFilterTab.values)
          Expanded(
            child: InkWell(
              onTap: () => context.read<ImportConfigBloc>().add(
                GalleryFilterChanged(tab),
              ),
              child: Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 10),
                child: Column(
                  children: [
                    Text(
                      switch (tab) {
                        GalleryFilterTab.all => 'All',
                        GalleryFilterTab.reels => 'Reels 9:16',
                        GalleryFilterTab.landscape => 'Landscape',
                      },
                      style: AppTextStyles.rowTitle.copyWith(
                        color: activeTab == tab
                            ? AppColors.textPrimary
                            : AppColors.textMuted,
                        fontWeight: activeTab == tab
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: 2.5,
                      width: activeTab == tab ? 28 : 0,
                      decoration: BoxDecoration(
                        color: AppColors.emerald,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildBottomBar(BuildContext context, MediaVideoItem? selected) {
    final enabled = selected != null;
    final durationText = selected != null
        ? DurationFormatter.formatHhMmSs(selected.durationMs)
        : '00:00:00';
    final infoText = selected != null
        ? '1 Video(s) | $durationText • ${selected.resolutionLabel}'
        : '0 Video(s) | Duration 00:00:00';

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.borderSubtle)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              infoText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.tabularTimestamp.copyWith(
                fontSize: 13,
                color: enabled
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          ElevatedButton(
            onPressed: enabled
                ? () {
                    final importBloc = context.read<ImportConfigBloc>();
                    final defaultSettings = context.read<SettingsBloc>().state;
                    importBloc.add(
                      ImportConfigInitialized(
                        video: selected,
                        defaultLanguageCode:
                            widget.initialLanguageCode ??
                            defaultSettings.defaultLanguageCode,
                        defaultDensity:
                            widget.initialDensity ??
                            defaultSettings.defaultDensity,
                        initialPreset: widget.initialPreset,
                      ),
                    );
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => BlocProvider.value(
                          value: importBloc,
                          child: const TranscriptionConfigPage(),
                        ),
                      ),
                    );
                  }
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.emerald,
              disabledBackgroundColor: AppColors.emeraldDisabled,
              foregroundColor: Colors.white,
              disabledForegroundColor: AppColors.textMuted,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'Next',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  void _showQuickPreview(BuildContext context, MediaVideoItem video) {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(video.title, style: AppTextStyles.sheetTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(
              aspectRatio: video.isPortrait ? 9 / 16 : 16 / 9,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: RealVideoPreview(
                  videoPath: video.filePath,
                  sceneKind: video.sceneKind,
                  thumbnailPath: video.thumbnailPath,
                  isPlaying: true,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '${DurationFormatter.formatMmSs(video.durationMs)} • '
              '${video.resolutionLabel}'
              '${video.hasAudioTrack ? "" : " • No Audio Stream"}',
              style: AppTextStyles.caption,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text(
              'Close',
              style: TextStyle(color: AppColors.goldBright),
            ),
          ),
        ],
      ),
    );
  }
}

class _MediaGridTile extends StatelessWidget {
  const _MediaGridTile({
    required this.video,
    required this.selected,
    required this.onTap,
    required this.onPreviewTap,
  });

  final MediaVideoItem video;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onPreviewTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected ? AppColors.emerald : Colors.transparent,
            width: 2.2,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4.5),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ProjectThumbnail(
                sceneKind: video.sceneKind,
                thumbnailPath: video.thumbnailPath,
                compact: true,
              ),
              if (!video.hasAudioTrack)
                Positioned(
                  top: 6,
                  left: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      'MUTED',
                      style: TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              Positioned(
                top: 6,
                right: 6,
                child: GestureDetector(
                  onTap: onPreviewTap,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.fullscreen_rounded,
                      size: 15,
                      color: selected ? AppColors.emeraldBright : Colors.white,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 6,
                bottom: 5,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    DurationFormatter.formatMmSs(video.durationMs),
                    style: AppTextStyles.tabularTimestamp.copyWith(
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
