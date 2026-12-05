import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/supported_countries.dart';
import '../../core/constants/token_cost_policy.dart';
import '../../core/constants/whisper_languages.dart';
import '../../core/di/injection_container.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/datasources/app_platform_service.dart';
import '../../domain/entities/caption_style_config.dart';
import '../../domain/entities/whisper_language.dart';
import '../blocs/credits/credits_bloc.dart';
import '../blocs/model_manager/model_manager_bloc.dart';
import '../blocs/settings/settings_bloc.dart';
import '../widgets/country_picker_sheet.dart';
import '../widgets/language_picker_sheet.dart';
import '../widgets/premium_sheet.dart';
import '../widgets/tokens_usage_sheet.dart';
import 'model_manager_page.dart';

/// Studio-themed Settings hub matching CapBitz's cinema dark glass palette,
/// featuring a glowing Pro banner, visual token rate breakdown, in-app updates,
/// and legal/community controls.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String _versionLabel = 'v1.0.0';
  bool _checkingUpdate = false;

  @override
  void initState() {
    super.initState();
    _loadAppInfo();
  }

  Future<void> _loadAppInfo() async {
    if (!sl.isRegistered<AppPlatformService>()) return;
    final info = await sl<AppPlatformService>().getAppInfo();
    if (!mounted) return;
    setState(() => _versionLabel = info.displayVersion);
  }

  void _openModelManager(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ModelManagerPage()));
  }

  void _showNotice(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openExternalLink(
    BuildContext context, {
    required String label,
    required String url,
  }) async {
    final opened = sl.isRegistered<AppPlatformService>()
        ? await sl<AppPlatformService>().openExternalUrl(url)
        : false;
    if (!context.mounted || opened) return;

    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    _showNotice(context, '$label link copied: $url');
  }

  Future<void> _rateUs(BuildContext context) async {
    final opened = sl.isRegistered<AppPlatformService>()
        ? await sl<AppPlatformService>().openPlayStoreListing()
        : false;
    if (!context.mounted || opened) return;
    _showNotice(
      context,
      'Open Google Play Store to rate ${AppConstants.playStoreTitle}',
    );
  }

  Future<void> _shareApp(BuildContext context) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          text:
              'Create auto AI video captions in Hindi, Hinglish & 99 languages with ${AppConstants.playStoreTitle}: ${AppConstants.playStoreUrl}',
          subject: AppConstants.playStoreTitle,
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      await Clipboard.setData(
        const ClipboardData(text: AppConstants.playStoreUrl),
      );
      if (!context.mounted) return;
      _showNotice(context, 'App link copied to clipboard');
    }
  }

  Future<void> _checkForUpdates(BuildContext context) async {
    if (_checkingUpdate || !sl.isRegistered<AppPlatformService>()) return;
    setState(() => _checkingUpdate = true);
    final platform = sl<AppPlatformService>();
    final check = await platform.checkForAppUpdate();
    if (!mounted) return;
    setState(() => _checkingUpdate = false);
    if (!context.mounted) return;

    if (check.isDownloaded) {
      final completed = await platform.completeFlexibleUpdate();
      if (!context.mounted || completed) return;
      _showNotice(
        context,
        'Restart CapBitz AI to finish installing the update.',
      );
      return;
    }

    if (check.hasUpdate) {
      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: AppColors.bottomSheet,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        builder: (sheetCtx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _SheetHandle(),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.emerald.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.system_update_rounded,
                        color: AppColors.emeraldBright,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'New App Update Available',
                            style: AppTextStyles.sheetTitle,
                          ),
                          Text(
                            check.availableVersionCode != null
                                ? 'Play Store build ${check.availableVersionCode} is ready'
                                : 'Download improvements and stability fixes',
                            style: AppTextStyles.caption,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (check.flexibleAllowed)
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(sheetCtx).pop();
                      platform.startFlexibleUpdate();
                    },
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: const Text('Download in Background'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.emerald,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                if (check.immediateAllowed) ...[
                  if (check.flexibleAllowed) const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(sheetCtx).pop();
                      platform.startImmediateUpdate();
                    },
                    icon: const Icon(Icons.flash_on_rounded, size: 18),
                    label: const Text('Update Now'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textPrimary,
                      side: const BorderSide(color: AppColors.border),
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
      return;
    }

    _showNotice(context, 'CapBitz AI is up to date ($_versionLabel)');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: BlocBuilder<SettingsBloc, SettingsState>(
        builder: (context, settingsState) {
          return BlocBuilder<ModelManagerBloc, ModelManagerState>(
            builder: (context, modelState) {
              final activeModel = modelState.activeModel;
              final country = SupportedCountries.byCode(
                settingsState.countryCode,
              );
              final defaultLang = WhisperLanguages.byCode(
                settingsState.defaultLanguageCode,
              );

              return BlocBuilder<CreditsBloc, CreditsState>(
                builder: (context, creditsState) {
                  return Stack(
                    children: [
                      // Subtle top atmospheric cinema backdrop fade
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
                                  (creditsState.isProSubscribed
                                          ? AppColors.heroGoldTop
                                          : AppColors.heroEmeraldTop)
                                      .withValues(alpha: 0.85),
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
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                          children: [
                            _buildStudioHeader(context, creditsState),
                            const SizedBox(height: 16),
                            _buildProBannerCard(context, creditsState),
                            const SizedBox(height: 14),
                            _buildTokenUsageCard(context, creditsState),
                            const SizedBox(height: 20),
                            const _SectionLabel(title: 'AI & SUBTITLE STUDIO'),
                            const SizedBox(height: 8),
                            _SettingsGroupCard(
                              items: [
                                _SettingsRowData(
                                  icon: Icons.memory_rounded,
                                  accentColor: AppColors.emeraldBright,
                                  title: 'AI Speech Models',
                                  subtitle: activeModel != null
                                      ? '${activeModel.sizeMb.round()} MB ready on device'
                                      : 'Select Whisper GGML engine',
                                  trailingBadge: activeModel?.title ?? 'Select',
                                  onTap: () => _openModelManager(context),
                                ),
                                _SettingsRowData(
                                  icon: Icons.toll_rounded,
                                  accentColor: AppColors.goldBright,
                                  title: 'Tokens & Usage Guide',
                                  subtitle: creditsState.isProSubscribed
                                      ? 'Unlimited renders & exports'
                                      : '+${creditsState.dailyDepositAmount}/day default • 5 to 35 per video',
                                  trailingText: creditsState.isProSubscribed
                                      ? 'Unlimited (Pro)'
                                      : '${creditsState.credits} left',
                                  onTap: () => TokensUsageSheet.show(context),
                                ),
                                _SettingsRowData(
                                  icon: Icons.language_rounded,
                                  accentColor: AppColors.emeraldBright,
                                  title: 'Default Subtitle Language',
                                  subtitle:
                                      'Applies to captions & templates — UI stays English',
                                  trailingText: defaultLang.name,
                                  onTap: () async {
                                    final picked =
                                        await LanguagePickerSheet.show(
                                          context,
                                          selectedCode:
                                              settingsState.defaultLanguageCode,
                                        );
                                    if (picked != null && context.mounted) {
                                      context.read<SettingsBloc>().add(
                                        DefaultLanguageChanged(picked),
                                      );
                                    }
                                  },
                                ),
                                _SettingsRowData(
                                  icon: Icons.public_rounded,
                                  accentColor: const Color(0xFF5EC2FF),
                                  title: 'Country & Region',
                                  trailingText:
                                      '${country.flag} ${country.name}',
                                  onTap: () async {
                                    final picked =
                                        await CountryPickerSheet.show(
                                          context,
                                          selectedCode:
                                              settingsState.countryCode,
                                        );
                                    if (picked != null && context.mounted) {
                                      context.read<SettingsBloc>().add(
                                        DefaultCountryChanged(picked),
                                      );
                                    }
                                  },
                                ),
                                _SettingsRowData(
                                  icon: Icons.subtitles_outlined,
                                  accentColor: AppColors.goldBright,
                                  title: 'Default Caption Density',
                                  trailingText:
                                      settingsState.defaultDensity.shortLabel,
                                  onTap: () => _showDensityPicker(
                                    context,
                                    settingsState,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            const _SectionLabel(title: 'EXPORT & TYPOGRAPHY'),
                            const SizedBox(height: 8),
                            _SettingsGroupCard(
                              items: [
                                _SettingsRowData(
                                  icon: Icons.high_quality_outlined,
                                  accentColor: AppColors.emeraldBright,
                                  title: 'Default Export Quality',
                                  subtitle:
                                      settingsState.defaultResolution.detail,
                                  trailingText:
                                      settingsState.defaultResolution.label,
                                  onTap: () => _showResolutionPicker(
                                    context,
                                    settingsState,
                                  ),
                                ),
                                _SettingsRowData(
                                  icon: Icons.font_download_outlined,
                                  accentColor: AppColors.goldBright,
                                  title: 'Indic Subtitle Fonts',
                                  subtitle:
                                      'Devanagari, Tamil, Telugu, Bengali, Gujarati',
                                  trailingText: '6 Noto Fonts',
                                  onTap: () => _showIndicFontsDialog(context),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            const _SectionLabel(title: 'UPDATES & COMMUNITY'),
                            const SizedBox(height: 8),
                            _SettingsGroupCard(
                              items: [
                                _SettingsRowData(
                                  icon: Icons.system_update_rounded,
                                  accentColor: AppColors.emeraldBright,
                                  title: 'Check for Updates',
                                  subtitle: _checkingUpdate
                                      ? 'Checking Google Play Store...'
                                      : 'Play In-App Updates ($_versionLabel)',
                                  trailingBadge:
                                      sl.isRegistered<AppPlatformService>() &&
                                          sl<AppPlatformService>()
                                              .updateReadyToInstall
                                              .value
                                      ? 'Restart'
                                      : _versionLabel,
                                  onTap: () => _checkForUpdates(context),
                                ),
                                _SettingsRowData(
                                  icon: Icons.star_rate_rounded,
                                  accentColor: AppColors.goldBright,
                                  title: 'Rate Us',
                                  subtitle: 'Support CapBitz AI on Google Play',
                                  onTap: () => _rateUs(context),
                                ),
                                _SettingsRowData(
                                  icon: Icons.share_rounded,
                                  accentColor: const Color(0xFF5EC2FF),
                                  title: 'Share CapBitz AI',
                                  subtitle: 'Invite creators & friends',
                                  onTap: () => _shareApp(context),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            const _SectionLabel(title: 'LEGAL & SUPPORT'),
                            const SizedBox(height: 8),
                            _SettingsGroupCard(
                              items: [
                                _SettingsRowData(
                                  icon: Icons.privacy_tip_outlined,
                                  accentColor: AppColors.emeraldBright,
                                  title: 'Privacy Policy',
                                  subtitle:
                                      'How CapBitz AI handles media & data',
                                  onTap: () => _openExternalLink(
                                    context,
                                    label: 'Privacy Policy',
                                    url: AppConstants.privacyPolicyUrl,
                                  ),
                                ),
                                _SettingsRowData(
                                  icon: Icons.description_outlined,
                                  accentColor: AppColors.textSecondary,
                                  title: 'Terms & Conditions',
                                  subtitle:
                                      'Usage terms, tokens & subscriptions',
                                  onTap: () => _openExternalLink(
                                    context,
                                    label: 'Terms & Conditions',
                                    url: AppConstants.termsConditionsUrl,
                                  ),
                                ),
                                _SettingsRowData(
                                  icon: Icons.mail_outline_rounded,
                                  accentColor: AppColors.redBright,
                                  title: 'Send Feedback & Support',
                                  subtitle: AppConstants.supportEmail,
                                  onTap: () async {
                                    final opened =
                                        sl.isRegistered<AppPlatformService>()
                                        ? await sl<AppPlatformService>()
                                              .sendFeedbackEmail()
                                        : false;
                                    if (!context.mounted || opened) return;
                                    await Clipboard.setData(
                                      const ClipboardData(
                                        text: AppConstants.supportEmail,
                                      ),
                                    );
                                    if (!context.mounted) return;
                                    _showNotice(
                                      context,
                                      'Support email copied: ${AppConstants.supportEmail}',
                                    );
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            const _SectionLabel(title: 'STORAGE & ABOUT'),
                            const SizedBox(height: 8),
                            _SettingsGroupCard(
                              items: [
                                _SettingsRowData(
                                  icon: Icons.cleaning_services_outlined,
                                  accentColor: AppColors.redBright,
                                  title: 'Clear Cache',
                                  subtitle: 'Temporary audio & render files',
                                  trailingBadge:
                                      '${settingsState.cacheSizeMb.toStringAsFixed(2)} MB',
                                  onTap: () {
                                    context.read<SettingsBloc>().add(
                                      const ClearCacheRequested(),
                                    );
                                    _showNotice(
                                      context,
                                      'Cleared temporary WAV and render cache',
                                    );
                                  },
                                ),
                                _SettingsRowData(
                                  icon: Icons.info_outline_rounded,
                                  accentColor: AppColors.textSecondary,
                                  title: 'About CapBitz AI',
                                  trailingText: _versionLabel,
                                  onTap: () => _showAboutDialog(context),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildStudioHeader(BuildContext context, CreditsState creditsState) {
    final String planPill;
    final Color pillColor;
    if (creditsState.isProSubscribed) {
      planPill = 'PRO MEMBER';
      pillColor = AppColors.goldBright;
    } else if (creditsState.hasTrialAccess) {
      planPill = 'TRIAL • ${creditsState.trialDaysRemaining}D LEFT';
      pillColor = AppColors.emeraldBright;
    } else {
      planPill = 'FREE PLAN';
      pillColor = AppColors.textSecondary;
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              gradient: const LinearGradient(
                colors: [AppColors.gold, AppColors.red],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.gold.withValues(alpha: 0.28),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(
              Icons.closed_caption_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Flexible(
                      child: Text(
                        AppConstants.playStoreTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.sectionTitle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: pillColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: pillColor.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        planPill,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: pillColor,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  creditsState.isProSubscribed
                      ? 'All studio AI models & 1080p HD exports unlocked'
                      : 'Settings & Studio Preferences • App UI in English',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProBannerCard(BuildContext context, CreditsState creditsState) {
    final isPro = creditsState.isProSubscribed;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isPro
              ? [
                  AppColors.heroEmeraldTop.withValues(alpha: 0.85),
                  AppColors.surface,
                ]
              : [AppColors.heroGoldTop, AppColors.surface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: (isPro ? AppColors.emeraldBright : AppColors.goldBright)
              .withValues(alpha: 0.42),
        ),
        boxShadow: [
          BoxShadow(
            color: (isPro ? AppColors.emerald : AppColors.gold).withValues(
              alpha: 0.14,
            ),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        gradient: AppColors.goldBadgeGradient,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          Icon(
                            Icons.workspace_premium_rounded,
                            size: 13,
                            color: AppColors.onAccent,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'PRO',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: AppColors.onAccent,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        isPro ? 'Studio Plan Active' : '50% OFF Launch Offer',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption.copyWith(
                          color: isPro
                              ? AppColors.emeraldBright
                              : AppColors.goldBright,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  isPro
                      ? 'All Pro AI models, ad-free 1080p HD exports & unlimited tokens active.'
                      : 'Unlock ad-free 1080p HD exports, unlimited tokens & all Pro AI models.',
                  style: AppTextStyles.body.copyWith(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ElevatedButton(
            onPressed: () => PremiumSheet.show(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: isPro ? AppColors.emerald : AppColors.gold,
              foregroundColor: isPro ? Colors.white : AppColors.onAccent,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            child: Text(
              isPro ? 'Active' : 'Upgrade',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTokenUsageCard(BuildContext context, CreditsState creditsState) {
    return InkWell(
      onTap: () => TokensUsageSheet.show(context),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.36)),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.gold.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.toll_rounded,
                size: 19,
                color: AppColors.goldBright,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    creditsState.isProSubscribed
                        ? 'Unlimited Tokens (Pro Active)'
                        : '${creditsState.credits} Tokens Remaining',
                    style: AppTextStyles.rowTitle.copyWith(
                      color: AppColors.goldBright,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '+${creditsState.dailyDepositAmount} added daily • Earn +${TokenCostPolicy.watchAdRewardTokens} by watching an ad',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.emerald.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Text(
                    'Details',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.emeraldBright,
                    ),
                  ),
                  SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: AppColors.emeraldBright,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showDensityPicker(
    BuildContext context,
    SettingsState state,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.bottomSheet,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _SheetHandle(),
              const SizedBox(height: 14),
              const Text(
                'Default Caption Density',
                style: AppTextStyles.sheetTitle,
              ),
              const SizedBox(height: 12),
              for (final density in CaptionDensity.values)
                _PickerOptionCard(
                  title: density.displayName,
                  selected: state.defaultDensity == density,
                  onTap: () {
                    context.read<SettingsBloc>().add(
                      DefaultDensityChanged(density),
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

  Future<void> _showResolutionPicker(
    BuildContext context,
    SettingsState state,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.bottomSheet,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _SheetHandle(),
              const SizedBox(height: 14),
              const Text(
                'Default Export Resolution',
                style: AppTextStyles.sheetTitle,
              ),
              const SizedBox(height: 12),
              for (final res in ExportResolution.values)
                _PickerOptionCard(
                  title: res.label,
                  subtitle: res.detail,
                  selected: state.defaultResolution == res,
                  onTap: () {
                    context.read<SettingsBloc>().add(
                      DefaultResolutionChanged(res),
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

  void _showIndicFontsDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.bottomSheet,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.borderSubtle),
        ),
        title: const Text(
          'Bundled Subtitle Fonts',
          style: AppTextStyles.sheetTitle,
        ),
        content: const Text(
          'Registered in assets/fonts/ for FFmpeg libass burn-in:\n\n'
          '• NotoSans-Bold.ttf (Latin / Global)\n'
          '• NotoSansDevanagari-Bold.ttf (Hindi / Marathi)\n'
          '• NotoSansBengali-Bold.ttf (Bengali)\n'
          '• NotoSansGujarati-Bold.ttf (Gujarati)\n'
          '• NotoSansTamil-Bold.ttf (Tamil)\n'
          '• NotoSansTelugu-Bold.ttf (Telugu)',
          style: AppTextStyles.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text(
              'Close',
              style: TextStyle(
                color: AppColors.emeraldBright,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showAboutDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.bottomSheet,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.borderSubtle),
        ),
        title: const Text(
          AppConstants.playStoreTitle,
          style: AppTextStyles.sheetTitle,
        ),
        content: const Text(
          'Smart AI video caption & creator subtitle studio.\n\n'
          '• Daily free tokens deposited to your account every day\n'
          '• 1-Month Free Pro Trial unlocking all high-accuracy Indic models\n'
          '• FFmpeg Kit Full (LGPL) with libass & Noto Indic font rendering.',
          style: AppTextStyles.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text(
              'OK',
              style: TextStyle(
                color: AppColors.emeraldBright,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
          color: AppColors.textMuted,
        ),
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: AppColors.border,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

class _PickerOptionCard extends StatelessWidget {
  const _PickerOptionCard({
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.emerald.withValues(alpha: 0.14)
                : AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? AppColors.emeraldBright
                  : AppColors.borderSubtle,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.rowTitle.copyWith(
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: AppTextStyles.caption),
                    ],
                  ],
                ),
              ),
              Icon(
                selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: selected ? AppColors.emeraldBright : AppColors.iconMuted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsRowData {
  const _SettingsRowData({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.trailingText,
    this.trailingBadge,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final String? subtitle;
  final String? trailingText;
  final String? trailingBadge;
  final VoidCallback onTap;
}

class _SettingsGroupCard extends StatelessWidget {
  const _SettingsGroupCard({required this.items});

  final List<_SettingsRowData> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, indent: 60, color: AppColors.divider),
            InkWell(
              onTap: items[i].onTap,
              borderRadius: BorderRadius.vertical(
                top: i == 0 ? const Radius.circular(16) : Radius.zero,
                bottom: i == items.length - 1
                    ? const Radius.circular(16)
                    : Radius.zero,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: items[i].accentColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        items[i].icon,
                        size: 19,
                        color: items[i].accentColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(items[i].title, style: AppTextStyles.rowTitle),
                          if (items[i].subtitle != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              items[i].subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.caption.copyWith(
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (items[i].trailingBadge != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.borderSubtle),
                        ),
                        child: Text(
                          items[i].trailingBadge!,
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ] else if (items[i].trailingText != null) ...[
                      const SizedBox(width: 8),
                      Flexible(
                        flex: 3,
                        child: Text(
                          items[i].trailingText!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 19,
                      color: AppColors.iconMuted,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
