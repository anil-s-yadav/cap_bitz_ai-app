import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/supported_countries.dart';
import '../../core/constants/token_cost_policy.dart';
import '../../core/constants/whisper_languages.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../domain/entities/caption_style_config.dart';
import '../../domain/entities/whisper_language.dart';
import '../blocs/credits/credits_bloc.dart';
import '../blocs/model_manager/model_manager_bloc.dart';
import '../blocs/navigation/navigation_cubit.dart';
import '../blocs/settings/settings_bloc.dart';
import '../widgets/active_model_pill.dart';
import '../widgets/country_picker_sheet.dart';
import '../widgets/language_picker_sheet.dart';
import '../widgets/notifications_sheet.dart';
import '../widgets/premium_sheet.dart';
import '../widgets/tokens_usage_sheet.dart';
import '../widgets/top_bar_right_actions.dart';
import 'model_manager_page.dart';

/// Settings screen with obsidian dark cards,
/// header row, featured gold CTA banner, and clean chevron list rows.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  void _openModelManager(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ModelManagerPage()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: BlocBuilder<SettingsBloc, SettingsState>(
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
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 92),
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: ActiveModelPill(
                                onTap: () => _openModelManager(context),
                              ),
                            ),
                            const SizedBox(width: 8),
                            TopBarRightActions(
                              onNotificationsTap: () =>
                                  NotificationsSheet.show(context),
                              onPremiumTap: () => PremiumSheet.show(context),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _buildProfileHeader(context, creditsState),
                        const SizedBox(height: 16),
                        _buildProBannerCard(context, creditsState),
                        const SizedBox(height: 14),
                        _buildTokenUsageCard(context, creditsState),
                        const SizedBox(height: 14),
                        _SettingsGroupCard(
                          items: [
                            _SettingsRowData(
                              icon: Icons.memory_rounded,
                              title: 'AI Speech Models',
                              trailingText: activeModel != null
                                  ? '${activeModel.title} (${activeModel.sizeMb.round()} MB)'
                                  : 'Choose Model',
                              onTap: () => _openModelManager(context),
                            ),
                            _SettingsRowData(
                              icon: Icons.toll_rounded,
                              title: 'Tokens & Usage Guide',
                              trailingText: creditsState.isProSubscribed
                                  ? 'Unlimited (Pro)'
                                  : '${creditsState.credits} left (+${creditsState.dailyDepositAmount}/day)',
                              onTap: () => TokensUsageSheet.show(context),
                            ),
                            _SettingsRowData(
                              icon: Icons.public_rounded,
                              title: 'Country & Region',
                              trailingText: '${country.flag} ${country.name}',
                              onTap: () async {
                                final picked = await CountryPickerSheet.show(
                                  context,
                                  selectedCode: settingsState.countryCode,
                                );
                                if (picked != null && context.mounted) {
                                  context.read<SettingsBloc>().add(
                                    DefaultCountryChanged(picked),
                                  );
                                }
                              },
                            ),
                            _SettingsRowData(
                              icon: Icons.language_rounded,
                              title: 'Default Subtitle Language',
                              trailingText:
                                  '${defaultLang.name} (Subtitles only)',
                              onTap: () async {
                                final picked = await LanguagePickerSheet.show(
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
                              icon: Icons.subtitles_outlined,
                              title: 'Default Caption Density',
                              trailingText:
                                  settingsState.defaultDensity.shortLabel,
                              onTap: () =>
                                  _showDensityPicker(context, settingsState),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _SettingsGroupCard(
                          items: [
                            _SettingsRowData(
                              icon: Icons.high_quality_outlined,
                              title: 'Default Export Quality',
                              trailingText:
                                  settingsState.defaultResolution.label,
                              onTap: () =>
                                  _showResolutionPicker(context, settingsState),
                            ),
                            _SettingsRowData(
                              icon: Icons.font_download_outlined,
                              title: 'Indic Subtitle Fonts',
                              trailingText: '6 Noto Fonts',
                              onTap: () => _showIndicFontsDialog(context),
                            ),
                            _SettingsRowData(
                              icon: Icons.rocket_launch_outlined,
                              title: 'Preview First-Launch Setup',
                              onTap: () => context
                                  .read<NavigationCubit>()
                                  .showCountryLanguageSetup(true),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _SettingsGroupCard(
                          items: [
                            _SettingsRowData(
                              icon: Icons.cleaning_services_outlined,
                              title: 'Clear Cache',
                              trailingText:
                                  '${settingsState.cacheSizeMb.toStringAsFixed(2)} MB',
                              onTap: () {
                                context.read<SettingsBloc>().add(
                                  const ClearCacheRequested(),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Cleared temporary WAV and render cache',
                                    ),
                                  ),
                                );
                              },
                            ),
                            _SettingsRowData(
                              icon: Icons.info_outline_rounded,
                              title: 'About CapBitz AI',
                              onTap: () => _showAboutDialog(context),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildProfileHeader(BuildContext context, CreditsState creditsState) {
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [AppColors.gold, AppColors.red],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: const Icon(
            Icons.closed_caption_rounded,
            color: Colors.white,
            size: 25,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                AppConstants.playStoreTitle,
                style: AppTextStyles.sectionTitle,
              ),
              const SizedBox(height: 2),
              Text(
                creditsState.isProSubscribed
                    ? 'CapBitz Pro Member • All Models Unlocked'
                    : creditsState.hasTrialAccess
                    ? '1-Month Free Trial (${creditsState.trialDaysRemaining}d left) • ${creditsState.credits} Tokens'
                    : 'Free Plan • ${creditsState.credits} Tokens (+${creditsState.dailyDepositAmount}/day)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProBannerCard(BuildContext context, CreditsState creditsState) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.workspace_premium_rounded,
                      size: 18,
                      color: AppColors.goldBright,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'PRO',
                      style: AppTextStyles.sectionTitle.copyWith(
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  creditsState.isProSubscribed
                      ? 'All paid Pro AI models, ad-free exports & unlimited tokens active.'
                      : 'All Pro AI models free for 1 month! Upgrade for ad-free HD exports & unlimited credits.',
                  style: AppTextStyles.body.copyWith(fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ElevatedButton(
            onPressed: () => PremiumSheet.show(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.gold,
              foregroundColor: AppColors.onAccent,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            child: Text(
              creditsState.isProSubscribed ? 'Active' : 'Upgrade',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTokenUsageCard(BuildContext context, CreditsState creditsState) {
    return InkWell(
      onTap: () => TokensUsageSheet.show(context),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.34)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.toll_rounded,
                  size: 18,
                  color: AppColors.goldBright,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    creditsState.isProSubscribed
                        ? 'Unlimited Tokens (Pro Active)'
                        : '${creditsState.credits} Tokens Remaining',
                    style: AppTextStyles.rowTitle.copyWith(
                      color: AppColors.goldBright,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const Text(
                  'Details',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.emeraldBright,
                  ),
                ),
                const SizedBox(width: 2),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: AppColors.emeraldBright,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '+${creditsState.dailyDepositAmount} tokens added daily by default • Watch Ad (+${TokenCostPolicy.watchAdRewardTokens})',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Token Usage: Under 10m = 5 • 10–30m = 10 • 30–60m = 20 • 1h+ = 35 (same rates apply on regenerates).',
              style: AppTextStyles.caption,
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
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Default Caption Density',
                style: AppTextStyles.sheetTitle,
              ),
              const SizedBox(height: 12),
              for (final density in CaptionDensity.values)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    density.displayName,
                    style: AppTextStyles.rowTitle,
                  ),
                  trailing: state.defaultDensity == density
                      ? const Icon(
                          Icons.check_circle,
                          color: AppColors.emeraldBright,
                        )
                      : null,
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
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Default Export Resolution',
                style: AppTextStyles.sheetTitle,
              ),
              const SizedBox(height: 12),
              for (final res in ExportResolution.values)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(res.label, style: AppTextStyles.rowTitle),
                  subtitle: Text(res.detail, style: AppTextStyles.caption),
                  trailing: state.defaultResolution == res
                      ? const Icon(
                          Icons.check_circle,
                          color: AppColors.emeraldBright,
                        )
                      : null,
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
              style: TextStyle(color: AppColors.emeraldBright),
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
              style: TextStyle(color: AppColors.emeraldBright),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsRowData {
  const _SettingsRowData({
    required this.icon,
    required this.title,
    required this.onTap,
    this.trailingText,
  });

  final IconData icon;
  final String title;
  final String? trailingText;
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
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++)
            InkWell(
              onTap: items[i].onTap,
              borderRadius: BorderRadius.vertical(
                top: i == 0 ? const Radius.circular(14) : Radius.zero,
                bottom: i == items.length - 1
                    ? const Radius.circular(14)
                    : Radius.zero,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
                child: Row(
                  children: [
                    Icon(items[i].icon, size: 21, color: AppColors.iconMuted),
                    const SizedBox(width: 14),
                    Expanded(
                      flex: 3,
                      child: Text(
                        items[i].title,
                        style: AppTextStyles.rowTitle,
                      ),
                    ),
                    if (items[i].trailingText != null) ...[
                      const SizedBox(width: 8),
                      Flexible(
                        flex: 2,
                        child: Text(
                          items[i].trailingText!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: AppColors.iconMuted,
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
