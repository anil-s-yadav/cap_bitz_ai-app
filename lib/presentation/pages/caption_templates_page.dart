import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:video_player/video_player.dart';

import '../../core/di/injection_container.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/duration_formatter.dart';
import '../../data/datasources/caption_templates_catalog.dart';
import '../../domain/entities/caption_cue.dart';
import '../../domain/entities/caption_style_config.dart';
import '../../domain/entities/caption_template_item.dart';
import '../blocs/caption_editor/caption_editor_bloc.dart';
import '../widgets/caption_overlay_renderer.dart';
import '../widgets/mock_video_canvas.dart';
import 'caption_editor_page.dart';
import 'video_picker_page.dart';

/// Dedicated Caption Templates browser featuring poster photography,
/// animated word-by-word captions, and synchronized studio audio previews.
class CaptionTemplatesPage extends StatefulWidget {
  const CaptionTemplatesPage({super.key, this.initialTemplateId});

  final String? initialTemplateId;

  @override
  State<CaptionTemplatesPage> createState() => _CaptionTemplatesPageState();
}

class _CaptionTemplatesPageState extends State<CaptionTemplatesPage> {
  final List<CaptionTemplateItem> _allTemplates = CaptionTemplatesCatalog.all;
  CaptionTemplateCategory _selectedCategory = CaptionTemplateCategory.all;
  late CaptionTemplateItem _activeTemplate;

  VideoPlayerController? _audioController;
  bool _audioReady = false;
  bool _isPlaying = true;
  bool _isMuted = false;
  int _positionMs = 400;
  Timer? _tickTimer;
  int _loadEpoch = 0;

  @override
  void initState() {
    super.initState();
    _activeTemplate = _allTemplates.firstWhere(
      (t) => t.id == widget.initialTemplateId,
      orElse: () => _allTemplates.first,
    );
    _startTicker();
    _loadTemplateAudio(_activeTemplate, autoPlay: true);
  }

  @override
  void dispose() {
    _loadEpoch++;
    _tickTimer?.cancel();
    _audioController?.dispose();
    super.dispose();
  }

  void _startTicker() {
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted || !_isPlaying) return;
      final ctrl = _audioController;
      if (ctrl != null && _audioReady && ctrl.value.isInitialized) {
        final ms =
            ctrl.value.position.inMilliseconds % _activeTemplate.durationMs;
        if (ms != _positionMs) {
          setState(() => _positionMs = ms);
        }
      } else {
        setState(() {
          _positionMs = (_positionMs + 50) % _activeTemplate.durationMs;
        });
      }
    });
  }

  Future<void> _loadTemplateAudio(
    CaptionTemplateItem template, {
    required bool autoPlay,
  }) async {
    final epoch = ++_loadEpoch;
    final previous = _audioController;
    _audioController = null;
    if (mounted && _audioReady) {
      setState(() => _audioReady = false);
    }
    await previous?.dispose();

    final controller = VideoPlayerController.asset(template.audioAssetPath);
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(_isMuted ? 0.0 : 1.0);
      if (autoPlay && _isPlaying) {
        await controller.play();
      }
      if (!mounted || epoch != _loadEpoch) {
        await controller.dispose();
        return;
      }
      setState(() {
        _audioController = controller;
        _audioReady = true;
      });
    } catch (_) {
      // Tests or headless environments without native video/audio backend still
      // animate the template captions via the fallback timer cleanly.
      await controller.dispose();
    }
  }

  void _selectTemplate(CaptionTemplateItem template) {
    final alreadySelected = _activeTemplate.id == template.id;
    setState(() {
      _activeTemplate = template;
      _positionMs = alreadySelected ? _positionMs : 0;
      _isPlaying = true;
    });
    if (alreadySelected) {
      final ctrl = _audioController;
      if (ctrl != null && _audioReady) {
        ctrl.setVolume(_isMuted ? 0.0 : 1.0);
        if (!ctrl.value.isPlaying) ctrl.play();
      }
      return;
    }
    _loadTemplateAudio(template, autoPlay: true);
  }

  void _togglePlayPause() {
    final nextPlaying = !_isPlaying;
    setState(() => _isPlaying = nextPlaying);
    final ctrl = _audioController;
    if (ctrl != null && _audioReady) {
      if (nextPlaying) {
        ctrl.play();
      } else {
        ctrl.pause();
      }
    }
  }

  void _toggleMute() {
    final nextMuted = !_isMuted;
    setState(() => _isMuted = nextMuted);
    final ctrl = _audioController;
    if (ctrl != null && _audioReady) {
      ctrl.setVolume(nextMuted ? 0.0 : 1.0);
    }
  }

  Future<void> _pauseForNavigation() async {
    if (_isPlaying) {
      setState(() => _isPlaying = false);
    }
    final ctrl = _audioController;
    if (ctrl != null && _audioReady && ctrl.value.isPlaying) {
      await ctrl.pause();
    }
  }

  Future<void> _useOnMyVideo(CaptionTemplateItem template) async {
    await _pauseForNavigation();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoPickerPage(
          initialPreset: template.style.preset,
          initialDensity: template.density,
          initialLanguageCode: template.languageCode,
        ),
      ),
    );
  }

  Future<void> _openSampleInEditor(CaptionTemplateItem template) async {
    await _pauseForNavigation();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider(
          create: (_) =>
              sl<CaptionEditorBloc>()
                ..add(EditorProjectLoaded(template.toSampleProject())),
          child: const CaptionEditorPage(),
        ),
      ),
    );
  }

  List<CaptionTemplateItem> get _filteredTemplates {
    if (_selectedCategory == CaptionTemplateCategory.all) {
      return _allTemplates;
    }
    return _allTemplates.where((t) => t.category == _selectedCategory).toList();
  }

  CaptionCue? _activeCueFor(CaptionTemplateItem template, int posMs) {
    for (final cue in template.sampleCues) {
      if (posMs >= cue.startMs && posMs <= cue.endMs) {
        return cue;
      }
    }
    return template.sampleCues.firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredTemplates;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(),
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                      child: _buildCinemaStage(_activeTemplate),
                    ),
                  ),
                  SliverToBoxAdapter(child: _buildCategoryFilterBar()),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                    sliver: SliverGrid(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: 0.64,
                          ),
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final item = filtered[index];
                        final isSelected = item.id == _activeTemplate.id;
                        final pos = isSelected
                            ? _positionMs
                            : (item.sampleCues.first.startMs + 650);
                        return RepaintBoundary(
                          child: _TemplateGridCard(
                            key: ValueKey(item.id),
                            template: item,
                            isSelected: isSelected,
                            isPlaying: isSelected && _isPlaying,
                            isMuted: _isMuted,
                            activeCue: _activeCueFor(item, pos),
                            positionMs: pos,
                            onTap: () => _selectTemplate(item),
                            onUseTap: () => _useOnMyVideo(item),
                          ),
                        );
                      }, childCount: filtered.length),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.textPrimary,
              size: 20,
            ),
            onPressed: () => Navigator.of(context).pop(),
          ),
          const Expanded(
            child: Text(
              'Caption Templates',
              textAlign: TextAlign.center,
              style: AppTextStyles.screenTitle,
            ),
          ),
          InkWell(
            onTap: _toggleMute,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: _isMuted
                    ? AppColors.surface
                    : AppColors.emerald.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: _isMuted
                      ? AppColors.border
                      : AppColors.emeraldBright.withValues(alpha: 0.5),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _isMuted
                        ? Icons.volume_off_rounded
                        : Icons.volume_up_rounded,
                    size: 15,
                    color: _isMuted
                        ? AppColors.textMuted
                        : AppColors.emeraldBright,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _isMuted ? 'Muted' : 'Audio On',
                    style: AppTextStyles.caption.copyWith(
                      color: _isMuted
                          ? AppColors.textMuted
                          : AppColors.emeraldBright,
                      fontWeight: FontWeight.w700,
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

  Widget _buildCinemaStage(CaptionTemplateItem template) {
    final activeCue = _activeCueFor(template, _positionMs);
    final progress = (_positionMs / template.durationMs).clamp(0.0, 1.0);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: [
            Color.alphaBlend(
              template.accentColor.withValues(alpha: 0.14),
              AppColors.surface,
            ),
            AppColors.surface,
            AppColors.surfaceElevated,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: template.accentColor.withValues(alpha: 0.40),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: SizedBox(
          height: 256,
          child: Row(
            children: [
              AspectRatio(
                aspectRatio: 9 / 16,
                child: GestureDetector(
                  onTap: _togglePlayPause,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: template.accentColor.withValues(alpha: 0.55),
                        width: 1.3,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12.5),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          MockVideoCanvas(
                            sceneKind: template.sceneKind,
                            positionMs: _positionMs,
                            showWatermark: false,
                          ),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.15),
                                  Colors.black.withValues(alpha: 0.45),
                                ],
                              ),
                            ),
                          ),
                          CaptionOverlayRenderer(
                            cue: activeCue,
                            positionMs: _positionMs,
                            style: template.style,
                            scaleFactor: 0.62,
                          ),
                          if (!_isPlaying)
                            Center(
                              child: Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.58),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.play_arrow_rounded,
                                  color: Colors.white,
                                  size: 26,
                                ),
                              ),
                            ),
                          Positioned(
                            left: 6,
                            right: 6,
                            bottom: 6,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 3,
                                backgroundColor: Colors.white.withValues(
                                  alpha: 0.20,
                                ),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  template.accentColor,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: template.accentColor.withValues(
                                  alpha: 0.18,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                template.badgeLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: template.accentColor,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          onPressed: _togglePlayPause,
                          icon: Icon(
                            _isPlaying
                                ? Icons.pause_circle_filled_rounded
                                : Icons.play_circle_filled_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                          tooltip: _isPlaying
                              ? 'Pause preview'
                              : 'Play preview',
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      template.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.sectionTitle.copyWith(fontSize: 17),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      template.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(height: 1.3),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          _isMuted
                              ? Icons.music_off_rounded
                              : Icons.graphic_eq_rounded,
                          size: 15,
                          color: _isMuted
                              ? AppColors.textMuted
                              : template.accentColor,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            _isMuted
                                ? 'Preview audio muted'
                                : 'Studio voice & beat synced',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption.copyWith(
                              color: _isMuted
                                  ? AppColors.textMuted
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                        Text(
                          DurationFormatter.formatMmSs(_positionMs),
                          style: AppTextStyles.tabularTimestamp.copyWith(
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    ElevatedButton.icon(
                      onPressed: () => _useOnMyVideo(template),
                      icon: const Icon(
                        Icons.add_circle_outline_rounded,
                        size: 17,
                      ),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Use on My Video',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.emerald,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(38),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 7),
                    OutlinedButton.icon(
                      onPressed: () => _openSampleInEditor(template),
                      icon: const Icon(Icons.tune_rounded, size: 16),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Try Sample in Editor',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        side: const BorderSide(color: AppColors.border),
                        minimumSize: const Size.fromHeight(35),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryFilterBar() {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: CaptionTemplateCategory.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final cat = CaptionTemplateCategory.values[index];
          final selected = cat == _selectedCategory;
          return ChoiceChip(
            label: Text(cat.label),
            selected: selected,
            onSelected: (_) {
              setState(() => _selectedCategory = cat);
              final filtered = _filteredTemplates;
              if (filtered.isNotEmpty &&
                  !filtered.any((t) => t.id == _activeTemplate.id)) {
                _selectTemplate(filtered.first);
              }
            },
            backgroundColor: AppColors.surface,
            selectedColor: AppColors.emerald.withValues(alpha: 0.22),
            side: BorderSide(
              color: selected ? AppColors.emeraldBright : AppColors.border,
            ),
            labelStyle: AppTextStyles.caption.copyWith(
              color: selected
                  ? AppColors.emeraldBright
                  : AppColors.textSecondary,
              fontWeight: FontWeight.w700,
            ),
            showCheckmark: false,
            padding: const EdgeInsets.symmetric(horizontal: 8),
          );
        },
      ),
    );
  }
}

class _TemplateGridCard extends StatelessWidget {
  const _TemplateGridCard({
    super.key,
    required this.template,
    required this.isSelected,
    required this.isPlaying,
    required this.isMuted,
    required this.activeCue,
    required this.positionMs,
    required this.onTap,
    required this.onUseTap,
  });

  final CaptionTemplateItem template;
  final bool isSelected;
  final bool isPlaying;
  final bool isMuted;
  final CaptionCue? activeCue;
  final int positionMs;
  final VoidCallback onTap;
  final VoidCallback onUseTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? template.accentColor
                : Colors.white.withValues(alpha: 0.14),
            width: isSelected ? 1.8 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: (isSelected ? template.accentColor : Colors.black)
                  .withValues(alpha: isSelected ? 0.22 : 0.24),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12.5),
          child: Stack(
            fit: StackFit.expand,
            children: [
              MockVideoCanvas(
                sceneKind: template.sceneKind,
                positionMs: positionMs,
                compact: true,
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.12),
                      Colors.black.withValues(alpha: 0.85),
                    ],
                    stops: const [0.38, 1.0],
                  ),
                ),
              ),
              CaptionOverlayRenderer(
                cue: activeCue,
                positionMs: positionMs,
                style: template.style,
                scaleFactor: 0.56,
              ),
              Positioned(
                top: 8,
                left: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.68),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    template.badgeLabel,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: template.accentColor,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? template.accentColor
                        : Colors.black.withValues(alpha: 0.62),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isPlaying
                        ? (isMuted
                              ? Icons.volume_off_rounded
                              : Icons.graphic_eq_rounded)
                        : Icons.play_arrow_rounded,
                    size: 15,
                    color: isSelected ? AppColors.onAccent : Colors.white,
                  ),
                ),
              ),
              Positioned(
                left: 10,
                right: 10,
                bottom: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      template.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            template.style.preset.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: onUseTap,
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.emerald,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Use',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
