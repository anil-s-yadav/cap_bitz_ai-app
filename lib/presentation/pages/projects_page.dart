import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../core/constants/whisper_languages.dart';
import '../../core/di/injection_container.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/duration_formatter.dart';
import '../../domain/entities/caption_project.dart';
import '../../domain/entities/caption_style_config.dart';
import '../blocs/caption_editor/caption_editor_bloc.dart';
import '../blocs/projects/projects_bloc.dart';
import '../widgets/ad_banner_strip.dart';
import '../widgets/project_thumbnail.dart';
import '../widgets/srt_ass_preview_sheet.dart';
import 'caption_editor_page.dart';
import 'video_picker_page.dart';

/// Recent Projects library screen backed by ProjectsBloc.
class ProjectsPage extends StatelessWidget {
  const ProjectsPage({super.key});

  void _openEditor(BuildContext context, CaptionProject project) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider(
          create: (_) =>
              sl<CaptionEditorBloc>()..add(EditorProjectLoaded(project)),
          child: const CaptionEditorPage(),
        ),
      ),
    );
  }

  void _openVideoPicker(BuildContext context) {
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const VideoPickerPage()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 250,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppColors.heroCrimsonTop.withValues(alpha: 0.90),
                      AppColors.background,
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: BlocBuilder<ProjectsBloc, ProjectsState>(
              builder: (context, state) {
                final projects = state.filteredProjects;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Recent Projects',
                              style: AppTextStyles.heroTitle,
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: () => _openVideoPicker(context),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('New'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.red,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: TextField(
                        onChanged: (q) => context.read<ProjectsBloc>().add(
                          SearchProjectsChanged(q),
                        ),
                        style: AppTextStyles.rowTitle,
                        decoration: InputDecoration(
                          hintText: 'Search projects...',
                          hintStyle: AppTextStyles.body.copyWith(
                            color: AppColors.textMuted,
                          ),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: AppColors.iconMuted,
                          ),
                          filled: true,
                          fillColor: AppColors.surface,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.redBright,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 36,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: [
                          for (final filter in ProjectFilter.values) ...[
                            _FilterChip(
                              label: switch (filter) {
                                ProjectFilter.all => 'All',
                                ProjectFilter.reels => 'Reels 9:16',
                                ProjectFilter.landscape => 'Landscape 16:9',
                              },
                              selected: state.filter == filter,
                              onTap: () => context.read<ProjectsBloc>().add(
                                FilterProjectsChanged(filter),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: state.isLoading
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: AppColors.redBright,
                              ),
                            )
                          : projects.isEmpty
                          ? _EmptyProjectsState(
                              onImport: () => _openVideoPicker(context),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 92),
                              itemCount: projects.length + 1,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                if (index == projects.length) {
                                  return const Center(
                                    child: AdBannerStrip(
                                      margin: EdgeInsets.only(top: 6),
                                    ),
                                  );
                                }
                                final project = projects[index];
                                return _ProjectCard(
                                  project: project,
                                  onEdit: () => _openEditor(context, project),
                                  onPreviewSrt: () => SrtAssPreviewSheet.show(
                                    context,
                                    project: project,
                                  ),
                                  onDelete: () =>
                                      _confirmDelete(context, project),
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    CaptionProject project,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete Project?', style: AppTextStyles.sheetTitle),
        content: Text(
          'Remove "${project.title}" from your projects?',
          style: AppTextStyles.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      context.read<ProjectsBloc>().add(DeleteProjectRequested(project.id));
    }
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.red.withValues(alpha: 0.16)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? AppColors.redBright : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.caption.copyWith(
            color: selected ? AppColors.textPrimary : AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.project,
    required this.onEdit,
    required this.onPreviewSrt,
    required this.onDelete,
  });

  final CaptionProject project;
  final VoidCallback onEdit;
  final VoidCallback onPreviewSrt;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final lang = WhisperLanguages.byCode(project.languageCode);
    final editedText = DateFormat('MMM d, h:mm a').format(project.lastEdited);

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 68,
                height: 94,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ProjectThumbnail(
                        sceneKind: project.sceneKind,
                        thumbnailPath: project.thumbnailPath,
                        compact: true,
                      ),
                      Positioned(
                        right: 4,
                        bottom: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            DurationFormatter.formatMmSs(project.durationMs),
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      project.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.sectionTitle,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _MetaTag(
                          label: lang.nativeName,
                          color: AppColors.goldBright,
                        ),
                        _MetaTag(
                          label: project.style.preset.displayName,
                          color: AppColors.redBright,
                        ),
                        _MetaTag(
                          label: '${project.cues.length} cues',
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text('Edited $editedText', style: AppTextStyles.caption),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: const Icon(
                  Icons.more_vert_rounded,
                  color: AppColors.iconMuted,
                ),
                color: AppColors.surfaceElevated,
                onSelected: (value) {
                  if (value == 'edit') onEdit();
                  if (value == 'srt') onPreviewSrt();
                  if (value == 'delete') onDelete();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Re-edit Captions')),
                  PopupMenuItem(
                    value: 'srt',
                    child: Text('Inspect .SRT / .ASS'),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      'Delete Project',
                      style: TextStyle(color: AppColors.error),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaTag extends StatelessWidget {
  const _MetaTag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _EmptyProjectsState extends StatelessWidget {
  const _EmptyProjectsState({required this.onImport});

  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 66,
              height: 66,
              decoration: BoxDecoration(
                color: AppColors.red.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppColors.red.withValues(alpha: 0.35),
                ),
              ),
              child: const Icon(
                Icons.video_library_outlined,
                color: AppColors.redBright,
                size: 30,
              ),
            ),
            const SizedBox(height: 16),
            const Text('No Projects Found', style: AppTextStyles.sheetTitle),
            const SizedBox(height: 6),
            const Text(
              'Import a video from your device gallery to generate Bitz AI captions.',
              textAlign: TextAlign.center,
              style: AppTextStyles.body,
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: onImport,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.red,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Import Video',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
