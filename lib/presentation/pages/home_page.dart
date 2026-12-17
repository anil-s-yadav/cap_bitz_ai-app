import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/constants/whisper_languages.dart';
import '../../core/di/injection_container.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/duration_formatter.dart';
import '../../data/datasources/caption_templates_catalog.dart';
import '../../domain/entities/caption_project.dart';
import '../blocs/caption_editor/caption_editor_bloc.dart';
import '../blocs/credits/credits_bloc.dart';
// Phase 2/3 Cloud ASR replaces local GGML model manager:
// import '../blocs/model_manager/model_manager_bloc.dart';
import '../blocs/navigation/navigation_cubit.dart';
import '../blocs/projects/projects_bloc.dart';
import '../blocs/settings/settings_bloc.dart';
import '../widgets/ad_banner_strip.dart';
import '../widgets/caption_overlay_renderer.dart';
import '../widgets/mock_video_canvas.dart';
import '../widgets/notifications_sheet.dart';
import '../widgets/premium_sheet.dart';
import '../widgets/project_thumbnail.dart';
import '../widgets/tokens_usage_sheet.dart';
import '../widgets/top_bar_right_actions.dart';
import 'caption_editor_page.dart';
import 'caption_templates_page.dart';
// import 'model_manager_page.dart';
import 'video_picker_page.dart';

/// Home screen closely matching Screenshot 5's dark atmospheric layout.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const int _initialHeroPage = 6000;
  static const Duration _autoSlideInterval = Duration(seconds: 3);
  static const Duration _autoSlideDuration = Duration(milliseconds: 550);

  late final PageController _heroController = PageController(
    viewportFraction: 1.0,
    initialPage: _initialHeroPage,
  );
  Timer? _carouselTimer;
  int _heroPage = 0;
  bool _userDraggingCarousel = false;

  @override
  void initState() {
    super.initState();
    _startAutoSlideTimer();
  }

  void _startAutoSlideTimer() {
    _carouselTimer?.cancel();
    _carouselTimer = Timer(_autoSlideInterval, () async {
      if (!mounted) return;
      final isHomeActive =
          context.read<NavigationCubit>().state.tabIndex == 0 &&
          (ModalRoute.of(context)?.isCurrent ?? true);
      if (!_userDraggingCarousel &&
          _heroController.hasClients &&
          isHomeActive) {
        final currentPage = _heroController.page?.round() ?? _initialHeroPage;
        await _heroController.animateToPage(
          currentPage + 1,
          duration: _autoSlideDuration,
          curve: Curves.easeInOutCubic,
        );
      }
      if (mounted) {
        _startAutoSlideTimer();
      }
    });
  }

  void _jumpToSlide(int targetIndex, int slideCount) {
    if (!_heroController.hasClients) return;
    final currentAbsolute = _heroController.page?.round() ?? _initialHeroPage;
    final currentMod = currentAbsolute % slideCount;
    final delta = targetIndex - currentMod;
    _heroController.animateToPage(
      currentAbsolute + delta,
      duration: _autoSlideDuration,
      curve: Curves.easeInOutCubic,
    );
    _startAutoSlideTimer();
  }

  @override
  void dispose() {
    _carouselTimer?.cancel();
    _heroController.dispose();
    super.dispose();
  }

  // Phase 1 uses automatic Cloud ASR; local model manager hidden for now:
  // void _openModelManager() {
  //   Navigator.of(context).push(
  //     MaterialPageRoute<void>(builder: (_) => const ModelManagerPage()),
  //   );
  // }

  void _openVideoPicker() {
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const VideoPickerPage()));
  }

  void _openCaptionTemplates([String? initialTemplateId]) {
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            CaptionTemplatesPage(initialTemplateId: initialTemplateId),
      ),
    );
  }

  void _openEditor(CaptionProject project) {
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _buildTopHeroSection()),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildCaptionTemplatesSection(),
                const SizedBox(height: 22),
                _buildRecentProjectsSection(),
                const SizedBox(height: 16),
                const Center(child: AdBannerStrip()),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopHeroSection() {
    final defaultLangCode = context.select(
      (SettingsBloc b) => b.state.defaultLanguageCode,
    );
    final isPro = context.select((CreditsBloc b) => b.state.isProActive);
    final selectedLang = WhisperLanguages.byCode(defaultLangCode);
    final slides = [
      _HeroSlideData(
        titlePrefix: 'Auto ',
        titleAccent: 'Bitz AI',
        titleSuffix: ' Captions\nfor Any Video',
        subtitle: selectedLang.code == 'auto'
            ? 'Transcribe & style Reels in seconds'
            : 'Tailored for ${selectedLang.name} video subtitles',
        ctaLabel: 'Import Video',
        badgeTag: 'Bitz AI',
        accentColor: AppColors.emeraldBright,
        headerGlowColor: AppColors.heroEmeraldTop,
        cardTintColor: AppColors.emerald.withValues(alpha: 0.16),
        cardShadows: [
          BoxShadow(
            color: AppColors.emerald.withValues(alpha: 0.34),
            blurRadius: 48,
            spreadRadius: 6,
          ),
        ],
        ctaBackgroundColor: AppColors.emerald,
        ctaBorderColor: AppColors.emeraldBright,
        ctaTextColor: Colors.white,
        badgeGradient: AppColors.emeraldCtaGradient,
        badgeIconColor: AppColors.onAccent,
        icon: Icons.closed_caption_rounded,
        onTap: _openVideoPicker,
      ),
      _HeroSlideData(
        titlePrefix: 'Creator ',
        titleAccent: 'Templates',
        titleSuffix: '\n& Word Pop',
        subtitle: 'Kinetic subtitle presets synced to every word',
        ctaLabel: 'Explore Styles',
        badgeTag: '${CaptionTemplatesCatalog.all.length} Styles',
        accentColor: AppColors.goldBright,
        headerGlowColor: AppColors.heroGoldTop,
        cardTintColor: AppColors.gold.withValues(alpha: 0.12),
        cardShadows: [
          BoxShadow(
            color: AppColors.gold.withValues(alpha: 0.40),
            blurRadius: 52,
            spreadRadius: 6,
          ),
        ],
        ctaBackgroundColor: AppColors.gold.withValues(alpha: 0.20),
        ctaBorderColor: AppColors.goldBright.withValues(alpha: 0.78),
        ctaTextColor: const Color(0xFFFFE082),
        badgeGradient: AppColors.goldBadgeGradient,
        badgeIconColor: AppColors.onAccent,
        icon: Icons.auto_awesome_rounded,
        onTap: () => _openCaptionTemplates(),
      ),
      if (!isPro)
        _HeroSlideData(
          titlePrefix: 'Go Ad-Free ',
          titleAccent: 'CapBitz',
          titleSuffix: '\nPro Unlimited',
          subtitle: 'Zero ads, unlimited tokens & 1080p HD exports',
          ctaLabel: 'Go Pro',
          badgeTag: 'VIP Gold',
          accentColor: AppColors.goldBright,
          headerGlowColor: AppColors.heroGoldTop,
          cardTintColor: AppColors.gold.withValues(alpha: 0.12),
          cardShadows: [
            BoxShadow(
              color: AppColors.gold.withValues(alpha: 0.42),
              blurRadius: 56,
              spreadRadius: 8,
            ),
            BoxShadow(
              color: const Color(0xFFFFE082).withValues(alpha: 0.18),
              blurRadius: 28,
              spreadRadius: 2,
            ),
          ],
          ctaBackgroundColor: AppColors.gold.withValues(alpha: 0.20),
          ctaBorderColor: AppColors.goldBright.withValues(alpha: 0.78),
          ctaTextColor: const Color(0xFFFFE082),
          badgeGradient: AppColors.goldBadgeGradient,
          badgeIconColor: AppColors.onAccent,
          icon: Icons.workspace_premium_rounded,
          onTap: () => PremiumSheet.show(context),
        ),
    ];

    final activeHeroIndex = _heroPage.clamp(0, slides.length - 1);
    final activeSlide = slides[activeHeroIndex];

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  activeSlide.headerGlowColor,
                  Color.lerp(
                    AppColors.background,
                    activeSlide.accentColor,
                    0.22,
                  )!,
                  Color.lerp(
                    AppColors.background,
                    activeSlide.accentColor,
                    0.10,
                  )!,
                  AppColors.background,
                ],
                stops: const [0.0, 0.44, 0.78, 1.0],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
        ),
        // Expanded upper atmospheric light cloud behind the borderless hero slide
        Positioned(
          top: 24,
          right: -50,
          child: IgnorePointer(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 420),
              width: 340,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    activeSlide.accentColor.withValues(alpha: 0.34),
                    activeSlide.accentColor.withValues(alpha: 0.12),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.52, 1.0],
                ),
              ),
            ),
          ),
        ),
        // Expanded lower-left light bloom blurred behind Import Video frosted card
        Positioned(
          left: -40,
          bottom: 4,
          child: IgnorePointer(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 420),
              width: 340,
              height: 205,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    activeSlide.accentColor.withValues(alpha: 0.52),
                    activeSlide.accentColor.withValues(alpha: 0.22),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.54, 1.0],
                ),
              ),
            ),
          ),
        ),
        // Expanded lower-right light bloom blurred behind AI Models frosted card
        Positioned(
          right: -36,
          bottom: 10,
          child: IgnorePointer(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 420),
              width: 300,
              height: 190,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    activeSlide.accentColor.withValues(alpha: 0.40),
                    activeSlide.cardTintColor,
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.54, 1.0],
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 8),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Tooltip(
                        message: 'CapBitz',
                        child: Container(
                          height: 40,
                          padding: isPro
                              ? const EdgeInsets.symmetric(horizontal: 12)
                              : EdgeInsets.zero,
                          width: isPro ? null : 40,
                          decoration: BoxDecoration(
                            color: AppColors.surfacePill,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.closed_caption_rounded,
                                size: 20,
                                color: AppColors.emeraldBright,
                              ),
                              if (isPro) ...[
                                const SizedBox(width: 6),
                                const Text(
                                  'CapBitz',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (!isPro) ...[
                        TokensPill(onTap: () => TokensUsageSheet.show(context)),
                        const SizedBox(width: 6),
                      ],
                      TopBarRightActions(
                        onNotificationsTap: () =>
                            NotificationsSheet.show(context),
                        onPremiumTap: () => PremiumSheet.show(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 174,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (notification) {
                      if (notification is ScrollStartNotification &&
                          notification.dragDetails != null) {
                        _userDraggingCarousel = true;
                        _carouselTimer?.cancel();
                      } else if (notification is ScrollEndNotification &&
                          _userDraggingCarousel) {
                        _userDraggingCarousel = false;
                        _startAutoSlideTimer();
                      }
                      return false;
                    },
                    child: PageView.builder(
                      controller: _heroController,
                      padEnds: false,
                      clipBehavior: Clip.none,
                      onPageChanged: (index) =>
                          setState(() => _heroPage = index % slides.length),
                      itemBuilder: (context, index) {
                        return _HeroSlide(data: slides[index % slides.length]);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      for (var i = 0; i < slides.length; i++)
                        GestureDetector(
                          onTap: () => _jumpToSlide(i, slides.length),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            margin: const EdgeInsets.only(left: 5),
                            width: activeHeroIndex == i ? 24 : 10,
                            height: 3.5,
                            decoration: BoxDecoration(
                              color: activeHeroIndex == i
                                  ? slides[i].accentColor
                                  : AppColors.border,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _buildFeatureCardsRow(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFeatureCardsRow() {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: _HeroFeatureCard(
            title: 'Import Video',
            subtitle: 'Auto Captions',
            icon: Icons.closed_caption_rounded,
            badge: 'Bitz AI',
            gradientColors: [
              Colors.white.withValues(alpha: 0.18),
              AppColors.heroCardPrimaryStart.withValues(alpha: 0.36),
              AppColors.surface.withValues(alpha: 0.38),
            ],
            onTap: _openVideoPicker,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: _HeroFeatureCard(
            title: 'Templates',
            subtitle: '${CaptionTemplatesCatalog.all.length} Styles',
            icon: Icons.style_rounded,
            gradientColors: [
              Colors.white.withValues(alpha: 0.13),
              AppColors.heroCardSecondaryStart.withValues(alpha: 0.32),
              AppColors.surface.withValues(alpha: 0.36),
            ],
            onTap: () => _openCaptionTemplates(),
          ),
        ),
        /* Phase 1 Cloud ASR replaces AI Models setup card (keep for reference):
        _HeroFeatureCard(title: 'AI Models', ... onTap: _openModelManager),
        */
      ],
    );
  }

  Widget _buildRecentProjectsSection() {
    return BlocBuilder<ProjectsBloc, ProjectsState>(
      builder: (context, state) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    '🔥 Recent Projects',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.sectionTitle,
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => context.read<NavigationCubit>().selectTab(1),
                  child: Row(
                    children: [
                      Text(
                        'View more',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (state.projects.isEmpty)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.movie_creation_outlined,
                      color: AppColors.emeraldBright,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'No recent projects yet. Import a video to generate Bitz AI captions.',
                        style: AppTextStyles.body,
                      ),
                    ),
                    TextButton(
                      onPressed: _openVideoPicker,
                      child: const Text(
                        'Import',
                        style: TextStyle(color: AppColors.emeraldBright),
                      ),
                    ),
                  ],
                ),
              )
            else
              SizedBox(
                height: 174,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: state.projects.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final project = state.projects[index];
                    final lang = WhisperLanguages.byCode(project.languageCode);
                    return GestureDetector(
                      onTap: () => _openEditor(project),
                      child: Container(
                        width: 108,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.16),
                            width: 1.1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.28),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(11),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ProjectThumbnail(
                                sceneKind: project.sceneKind,
                                thumbnailPath: project.thumbnailPath,
                                compact: true,
                              ),
                              Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.transparent,
                                      Colors.black.withValues(alpha: 0.78),
                                    ],
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 6,
                                left: 6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    lang.code.toUpperCase(),
                                    style: const TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.goldBright,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 7,
                                right: 7,
                                bottom: 7,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      project.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                        height: 1.2,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      DurationFormatter.formatMmSs(
                                        project.durationMs,
                                      ),
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: AppColors.textSecondary,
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
                  },
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildCaptionTemplatesSection() {
    return BlocBuilder<SettingsBloc, SettingsState>(
      builder: (context, settingsState) {
        final langCode = settingsState.defaultLanguageCode;
        final templates = CaptionTemplatesCatalog.forLanguage(langCode);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    '🔥 Caption Template',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.sectionTitle,
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: _openCaptionTemplates,
                  child: Row(
                    children: [
                      Text(
                        'View more',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 164,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: templates.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final template = templates[index];
                  final cue = CaptionTemplatesCatalog.localizedPreviewCue(
                    template,
                    langCode,
                  );
                  return GestureDetector(
                    onTap: () => _openCaptionTemplates(template.id),
                    child: Container(
                      width: 108,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                          width: 1.1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.26),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(11),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            MockVideoCanvas(
                              sceneKind: template.sceneKind,
                              compact: true,
                            ),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.black.withValues(alpha: 0.14),
                                    Colors.black.withValues(alpha: 0.62),
                                  ],
                                  stops: const [0.35, 1.0],
                                ),
                              ),
                            ),
                            CaptionOverlayRenderer(
                              cue: cue,
                              positionMs: cue.startMs + 500,
                              style: template.style,
                              scaleFactor: 0.44,
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 5,
                                ),
                                color: Colors.black.withValues(alpha: 0.65),
                                child: Text(
                                  template.title,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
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
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _HeroSlideData {
  const _HeroSlideData({
    required this.titlePrefix,
    required this.titleAccent,
    required this.titleSuffix,
    required this.subtitle,
    required this.ctaLabel,
    required this.badgeTag,
    required this.accentColor,
    required this.headerGlowColor,
    required this.cardTintColor,
    required this.cardShadows,
    required this.ctaBackgroundColor,
    required this.ctaBorderColor,
    required this.ctaTextColor,
    required this.badgeGradient,
    required this.badgeIconColor,
    required this.icon,
    required this.onTap,
  });

  final String titlePrefix;
  final String titleAccent;
  final String titleSuffix;
  final String subtitle;
  final String ctaLabel;
  final String badgeTag;
  final Color accentColor;
  final Color headerGlowColor;
  final Color cardTintColor;
  final List<BoxShadow> cardShadows;
  final Color ctaBackgroundColor;
  final Color ctaBorderColor;
  final Color ctaTextColor;
  final Gradient badgeGradient;
  final Color badgeIconColor;
  final IconData icon;
  final VoidCallback onTap;
}

class _HeroSlide extends StatelessWidget {
  const _HeroSlide({required this.data});

  final _HeroSlideData data;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                RichText(
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  text: TextSpan(
                    style: AppTextStyles.heroTitle.copyWith(fontSize: 22.5),
                    children: [
                      TextSpan(text: data.titlePrefix),
                      TextSpan(
                        text: data.titleAccent,
                        style: TextStyle(color: data.accentColor),
                      ),
                      TextSpan(text: data.titleSuffix),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  data.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: data.onTap,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: data.ctaBackgroundColor,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: data.ctaBorderColor.withValues(alpha: 0.72),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: data.accentColor.withValues(alpha: 0.34),
                          blurRadius: 22,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            data.ctaLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: data.ctaTextColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 14,
                          color: data.ctaTextColor,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),
          GestureDetector(
            onTap: data.onTap,
            child: SizedBox(
              width: 108,
              height: 106,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  OverflowBox(
                    maxWidth: 220,
                    maxHeight: 220,
                    child: Container(
                      width: 196,
                      height: 196,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            data.accentColor.withValues(alpha: 0.34),
                            data.cardTintColor,
                            Colors.transparent,
                          ],
                          stops: const [0.0, 0.46, 1.0],
                        ),
                      ),
                    ),
                  ),
                  Container(
                    width: 96,
                    height: 96,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: data.accentColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(
                        color: data.accentColor.withValues(alpha: 0.28),
                      ),
                    ),
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        gradient: data.badgeGradient,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: data.accentColor.withValues(alpha: 0.52),
                            blurRadius: 36,
                            spreadRadius: 3,
                          ),
                          ...data.cardShadows,
                        ],
                      ),
                      child: Icon(
                        data.icon,
                        size: 34,
                        color: data.badgeIconColor,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.62),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: data.accentColor.withValues(alpha: 0.24),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                      child: Text(
                        data.badgeTag,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: data.accentColor,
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
}

class _HeroFeatureCard extends StatelessWidget {
  const _HeroFeatureCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.gradientColors,
    required this.onTap,
    this.badge,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> gradientColors;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.24),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                constraints: const BoxConstraints(minHeight: 98),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: gradientColors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                    width: 1,
                  ),
                ),
                child: Stack(
                  children: [
                    if (badge != null)
                      Positioned(
                        top: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.36),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            badge!,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: AppColors.goldBright,
                            ),
                          ),
                        ),
                      ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(icon, color: Colors.white, size: 24),
                        const SizedBox(height: 6),
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.rowTitle.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
