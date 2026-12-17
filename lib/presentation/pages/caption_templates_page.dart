import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:video_player/video_player.dart';

import '../../core/constants/whisper_languages.dart';
import '../../core/di/injection_container.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/duration_formatter.dart';
import '../../data/datasources/caption_templates_catalog.dart';
import '../../domain/entities/caption_cue.dart';
import '../../domain/entities/caption_style_config.dart';
import '../../domain/entities/caption_template_item.dart';
import '../blocs/caption_editor/caption_editor_bloc.dart';
import '../blocs/settings/settings_bloc.dart';
import '../widgets/ad_banner_strip.dart';
import '../widgets/caption_overlay_renderer.dart';
import '../widgets/language_picker_sheet.dart';
import '../widgets/mock_video_canvas.dart';
import 'caption_editor_page.dart';
import 'video_picker_page.dart';

/// Dedicated Caption Templates grid browser. Tapping any template card opens a
/// live bottom-sheet player with synchronized animated captions, preview audio,
/// and direct "Use in My Video" import trigger.
class CaptionTemplatesPage extends StatefulWidget {
  const CaptionTemplatesPage({super.key, this.initialTemplateId});

  final String? initialTemplateId;

  @override
  State<CaptionTemplatesPage> createState() => _CaptionTemplatesPageState();
}

class _CaptionTemplatesPageState extends State<CaptionTemplatesPage> {
  final List<CaptionTemplateItem> _allTemplates = CaptionTemplatesCatalog.all;
  CaptionTemplateCategory _selectedCategory = CaptionTemplateCategory.all;

  @override
  void initState() {
    super.initState();
    final initialId = widget.initialTemplateId;
    if (initialId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final match = _allTemplates.where((t) => t.id == initialId).firstOrNull;
        if (match != null) {
          _openTemplatePreviewSheet(match);
        }
      });
    }
  }

  List<CaptionTemplateItem> _filteredTemplatesFor(String langCode) {
    final ordered = CaptionTemplatesCatalog.forLanguage(langCode);
    if (_selectedCategory == CaptionTemplateCategory.all) {
      return ordered;
    }
    return ordered.where((t) => t.category == _selectedCategory).toList();
  }

  Future<void> _openTemplatePreviewSheet(CaptionTemplateItem template) async {
    final defaultLang = context.read<SettingsBloc>().state.defaultLanguageCode;
    final action = await showModalBottomSheet<_TemplateSheetAction>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bottomSheet,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _TemplatePreviewBottomSheet(
        template: template,
        selectedLanguageCode: defaultLang,
      ),
    );

    if (!mounted || action == null) return;

    if (action == _TemplateSheetAction.useInMyVideo) {
      await _launchVideoSelection(template);
    } else if (action == _TemplateSheetAction.trySample) {
      await _launchSampleEditor(template);
    }
  }

  Future<void> _launchVideoSelection(CaptionTemplateItem template) async {
    // Templates only define visual style & density; always honor the user's
    // selected default subtitle language (including 'auto' / Auto-Detect)
    // instead of forcing template.languageCode ('en').
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoPickerPage(
          initialPreset: template.style.preset,
          initialDensity: template.density,
        ),
      ),
    );
  }

  Future<void> _launchSampleEditor(CaptionTemplateItem template) async {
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

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsBloc, SettingsState>(
      builder: (context, settingsState) {
        final langCode = settingsState.defaultLanguageCode;
        final lang = WhisperLanguages.byCode(langCode);
        final filtered = _filteredTemplatesFor(langCode);

        return Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            child: Column(
              children: [
                _buildTopBar(filtered.length),
                _buildCategoryFilterBar(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: InkWell(
                    onTap: () async {
                      final picked = await LanguagePickerSheet.show(
                        context,
                        selectedCode: langCode,
                      );
                      if (picked != null && context.mounted) {
                        context.read<SettingsBloc>().add(
                          DefaultLanguageChanged(picked),
                        );
                      }
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.badgeNew.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.subtitles_outlined,
                            size: 16,
                            color: AppColors.badgeNew,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Showing ${lang.name} subtitle samples.',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          const Text(
                            'Change',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.goldBright,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.64,
                        ),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      final staticCue =
                          CaptionTemplatesCatalog.localizedPreviewCue(
                            item,
                            langCode,
                          );
                      final staticPos = staticCue.startMs + 650;
                      return RepaintBoundary(
                        child: _TemplateGridCard(
                          key: ValueKey(item.id),
                          template: item,
                          previewCue: staticCue,
                          previewPosMs: staticPos,
                          onTap: () => _openTemplatePreviewSheet(item),
                          onUseTap: () => _launchVideoSelection(item),
                        ),
                      );
                    },
                  ),
                ),
                const SafeArea(
                  top: false,
                  child: Center(
                    child: AdBannerStrip(
                      margin: EdgeInsets.fromLTRB(0, 6, 0, 8),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTopBar(int count) {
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
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              '$count Styles',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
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
            onSelected: (_) => setState(() => _selectedCategory = cat),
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

enum _TemplateSheetAction { useInMyVideo, trySample }

class _TemplatePreviewBottomSheet extends StatefulWidget {
  const _TemplatePreviewBottomSheet({
    required this.template,
    required this.selectedLanguageCode,
  });

  final CaptionTemplateItem template;
  final String selectedLanguageCode;

  @override
  State<_TemplatePreviewBottomSheet> createState() =>
      _TemplatePreviewBottomSheetState();
}

class _TemplatePreviewBottomSheetState
    extends State<_TemplatePreviewBottomSheet> {
  VideoPlayerController? _audioController;
  bool _audioReady = false;
  bool _isPlaying = true;
  bool _isMuted = false;
  bool _useLanguageBeat = false;
  int _audioEpoch = 0;
  int _positionMs = 0;
  Timer? _tickTimer;
  bool _disposed = false;

  bool get _hasLocalizedBeat => CaptionTemplatesCatalog.supportsLocalizedLoop(
    widget.selectedLanguageCode,
  );

  int get _activeDurationMs => _useLanguageBeat
      ? CaptionTemplatesCatalog.beatSfxDurationMs
      : widget.template.durationMs;

  String get _activeAudioAssetPath => _useLanguageBeat
      ? CaptionTemplatesCatalog.beatSfxAssetPath
      : widget.template.audioAssetPath;

  List<CaptionCue> get _activeCues => _useLanguageBeat
      ? CaptionTemplatesCatalog.localizedLoopCues(
          widget.template,
          widget.selectedLanguageCode,
        )
      : widget.template.sampleCues;

  @override
  void initState() {
    super.initState();
    _startTicker();
    _initAudio();
  }

  @override
  void dispose() {
    _disposed = true;
    _audioEpoch++;
    _tickTimer?.cancel();
    _audioController?.dispose();
    super.dispose();
  }

  void _startTicker() {
    _tickTimer = Timer.periodic(const Duration(milliseconds: 30), (_) {
      if (!mounted || !_isPlaying) return;
      final duration = _activeDurationMs;
      final ctrl = _audioController;
      if (ctrl != null && _audioReady && ctrl.value.isInitialized) {
        final ms = ctrl.value.position.inMilliseconds % duration;
        if (ms != _positionMs) {
          setState(() => _positionMs = ms);
        }
      } else {
        setState(() {
          _positionMs = (_positionMs + 30) % duration;
        });
      }
    });
  }

  Future<void> _initAudio() async {
    final epoch = ++_audioEpoch;
    final assetPath = _activeAudioAssetPath;
    final controller = VideoPlayerController.asset(assetPath);
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(_isMuted ? 0.0 : 1.0);
      if (_isPlaying && !_disposed && epoch == _audioEpoch) {
        await controller.play();
      }
      if (!mounted || _disposed || epoch != _audioEpoch) {
        await controller.dispose();
        return;
      }
      setState(() {
        _audioController = controller;
        _audioReady = true;
      });
    } catch (_) {
      // Headless/widget-test environments without native audio still run the
      // live animated caption loop smoothly via the fallback timer.
      await controller.dispose();
    }
  }

  Future<void> _setPreviewMode(bool useLanguageBeat) async {
    if (_useLanguageBeat == useLanguageBeat) return;
    final prev = _audioController;
    setState(() {
      _useLanguageBeat = useLanguageBeat;
      _audioController = null;
      _audioReady = false;
      _positionMs = 0;
    });
    await prev?.dispose();
    await _initAudio();
  }

  void _togglePlayPause() {
    final next = !_isPlaying;
    setState(() => _isPlaying = next);
    final ctrl = _audioController;
    if (ctrl != null && _audioReady) {
      if (next) {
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

  CaptionCue? _activeCueAt(int posMs) {
    final cues = _activeCues;
    for (final cue in cues) {
      if (posMs >= cue.startMs && posMs <= cue.endMs) {
        return cue;
      }
    }
    return cues.firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final template = widget.template;
    final selectedLang = WhisperLanguages.byCode(widget.selectedLanguageCode);
    final activeCue = _activeCueAt(_positionMs);
    final progress = (_positionMs / _activeDurationMs).clamp(0.0, 1.0);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: template.accentColor.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          template.badgeLabel,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: template.accentColor,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        template.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.sheetTitle,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: _toggleMute,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _isMuted
                          ? AppColors.surface
                          : AppColors.emerald.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(16),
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
                          size: 14,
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
                const SizedBox(width: 4),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 34,
                    minHeight: 34,
                  ),
                  icon: const Icon(Icons.close, color: AppColors.iconMuted),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            if (_hasLocalizedBeat) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _PreviewAudioChip(
                      label: 'Voice Demo',
                      icon: Icons.record_voice_over_rounded,
                      selected: !_useLanguageBeat,
                      onTap: () => _setPreviewMode(false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _PreviewAudioChip(
                      label: '${selectedLang.name} + Beat',
                      icon: Icons.music_note_rounded,
                      selected: _useLanguageBeat,
                      onTap: () => _setPreviewMode(true),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Center(
              child: SizedBox(
                height: 280,
                child: AspectRatio(
                  aspectRatio: 9 / 16,
                  child: GestureDetector(
                    onTap: _togglePlayPause,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: template.accentColor.withValues(alpha: 0.65),
                          width: 1.4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: template.accentColor.withValues(alpha: 0.22),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14.5),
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
                                    Colors.black.withValues(alpha: 0.22),
                                    Colors.black.withValues(alpha: 0.62),
                                  ],
                                  stops: const [0.30, 1.0],
                                ),
                              ),
                            ),
                            CaptionOverlayRenderer(
                              cue: activeCue,
                              positionMs: _positionMs,
                              style: template.style,
                              scaleFactor: 0.70,
                            ),
                            if (!_isPlaying)
                              Center(
                                child: Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.6),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 30,
                                  ),
                                ),
                              ),
                            Positioned(
                              left: 8,
                              right: 8,
                              bottom: 8,
                              child: Row(
                                children: [
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(3),
                                      child: LinearProgressIndicator(
                                        value: progress,
                                        minHeight: 3.5,
                                        backgroundColor: Colors.white
                                            .withValues(alpha: 0.22),
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                              template.accentColor,
                                            ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.65,
                                      ),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Text(
                                      DurationFormatter.formatMmSs(_positionMs),
                                      style: AppTextStyles.tabularTimestamp
                                          .copyWith(fontSize: 10),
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
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              template.subtitle,
              textAlign: TextAlign.center,
              style: AppTextStyles.body,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () =>
                  Navigator.of(context).pop(_TemplateSheetAction.useInMyVideo),
              icon: const Icon(Icons.video_library_rounded, size: 19),
              label: const Text(
                'Use in My Video',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.emerald,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () =>
                  Navigator.of(context).pop(_TemplateSheetAction.trySample),
              icon: const Icon(Icons.tune_rounded, size: 18),
              label: const Text('Try Sample in Editor'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
                side: const BorderSide(color: AppColors.border),
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TemplateGridCard extends StatelessWidget {
  const _TemplateGridCard({
    super.key,
    required this.template,
    required this.previewCue,
    required this.previewPosMs,
    required this.onTap,
    required this.onUseTap,
  });

  final CaptionTemplateItem template;
  final CaptionCue? previewCue;
  final int previewPosMs;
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
            color: Colors.white.withValues(alpha: 0.14),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.24),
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
                positionMs: previewPosMs,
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
                cue: previewCue,
                positionMs: previewPosMs,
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
                    color: Colors.black.withValues(alpha: 0.62),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    size: 16,
                    color: Colors.white,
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

class _PreviewAudioChip extends StatelessWidget {
  const _PreviewAudioChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.emerald.withValues(alpha: 0.22)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.emeraldBright : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 13,
              color: selected
                  ? AppColors.emeraldBright
                  : AppColors.textSecondary,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? AppColors.emeraldBright
                      : AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
