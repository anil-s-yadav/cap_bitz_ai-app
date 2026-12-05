import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/constants/supported_countries.dart';
import '../../core/constants/whisper_languages.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../domain/entities/country_option.dart';
import '../../domain/entities/whisper_language.dart';
import '../blocs/model_manager/model_manager_bloc.dart';
import '../blocs/navigation/navigation_cubit.dart';
import '../blocs/settings/settings_bloc.dart';
import '../widgets/country_picker_sheet.dart';
import '../widgets/language_picker_sheet.dart';

/// First-launch onboarding asking the user for Country & Language before entering the app.
class FirstLaunchSetupPage extends StatefulWidget {
  const FirstLaunchSetupPage({super.key});

  @override
  State<FirstLaunchSetupPage> createState() => _FirstLaunchSetupPageState();
}

class _FirstLaunchSetupPageState extends State<FirstLaunchSetupPage> {
  late String _selectedCountryCode;
  late String _selectedLanguageCode;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsBloc>().state;
    _selectedCountryCode = settings.countryCode;
    _selectedLanguageCode = settings.defaultLanguageCode;
  }

  CountryOption get _selectedCountry =>
      SupportedCountries.byCode(_selectedCountryCode);

  WhisperLanguage get _selectedLanguage =>
      WhisperLanguages.byCode(_selectedLanguageCode);

  List<CountryOption> get _quickCountries {
    final items = List<CountryOption>.from(SupportedCountries.pinned);
    if (!items.any((c) => c.code == _selectedCountry.code)) {
      items.insert(0, _selectedCountry);
    }
    return items;
  }

  List<WhisperLanguage> get _quickLanguages {
    final items = List<WhisperLanguage>.from(WhisperLanguages.pinned);
    final recCode = _selectedCountry.recommendedLanguageCode;
    if (!items.any((l) => l.code == recCode)) {
      items.insert(1, WhisperLanguages.byCode(recCode));
    }
    if (!items.any((l) => l.code == _selectedLanguage.code)) {
      items.insert(1, _selectedLanguage);
    }
    return items;
  }

  void _finishOnboarding() {
    context.read<SettingsBloc>()
      ..add(DefaultCountryChanged(_selectedCountryCode))
      ..add(DefaultLanguageChanged(_selectedLanguageCode));
    final modelState = context.read<ModelManagerBloc>().state;
    context.read<NavigationCubit>().completeCountryLanguageSetup(
      requiresModelDownload:
          !modelState.isLoading && !modelState.hasAnyDownloadedModel,
    );
  }

  Future<void> _openAllCountries() async {
    final picked = await CountryPickerSheet.show(
      context,
      selectedCode: _selectedCountryCode,
    );
    if (picked != null && mounted) {
      final country = SupportedCountries.byCode(picked);
      setState(() {
        _selectedCountryCode = country.code;
      });
    }
  }

  Future<void> _openAllLanguages() async {
    final picked = await LanguagePickerSheet.show(
      context,
      selectedCode: _selectedLanguageCode,
    );
    if (picked != null && mounted) {
      setState(() => _selectedLanguageCode = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedCountry = _selectedCountry;
    final selectedLanguage = _selectedLanguage;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Positioned(
            top: -70,
            left: -50,
            child: IgnorePointer(
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.emeraldBright.withValues(alpha: 0.24),
                      AppColors.emerald.withValues(alpha: 0.08),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 30,
            right: -60,
            child: IgnorePointer(
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.gold.withValues(alpha: 0.18),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 12, 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfacePill,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.closed_caption_rounded,
                              size: 16,
                              color: AppColors.emeraldBright,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'CapBitz AI',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: _finishOnboarding,
                        child: const Text(
                          'Skip',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                    children: [
                      RichText(
                        text: TextSpan(
                          style: AppTextStyles.heroTitle.copyWith(fontSize: 25),
                          children: const [
                            TextSpan(text: 'Welcome to '),
                            TextSpan(
                              text: 'CapBitz AI',
                              style: TextStyle(color: AppColors.emeraldBright),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'App menus always stay in English. Pick your country and default video subtitle language to tailor templates, fonts, and AI models.',
                        style: AppTextStyles.body,
                      ),
                      const SizedBox(height: 20),
                      _SetupSectionHeader(
                        stepLabel: '1. Select Country',
                        actionLabel: 'All countries',
                        accentColor: AppColors.emeraldBright,
                        onActionTap: _openAllCountries,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final country in _quickCountries)
                            _ChoiceChipCard(
                              leading: country.flag,
                              title: country.name,
                              selected: country.code == _selectedCountryCode,
                              accentColor: AppColors.emeraldBright,
                              onTap: () => setState(() {
                                _selectedCountryCode = country.code;
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      _SetupSectionHeader(
                        stepLabel: '2. Caption Language',
                        actionLabel: 'All languages',
                        accentColor: AppColors.goldBright,
                        onActionTap: _openAllLanguages,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'For video subtitles & templates only — app interface stays in English',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.emeraldBright,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final lang in _quickLanguages)
                            _ChoiceChipCard(
                              title: lang.nativeName == lang.name
                                  ? lang.name
                                  : '${lang.name} • ${lang.nativeName}',
                              selected: lang.code == _selectedLanguageCode,
                              accentColor: AppColors.goldBright,
                              badgeText:
                                  lang.code ==
                                      selectedCountry.recommendedLanguageCode
                                  ? 'Suggested'
                                  : null,
                              onTap: () => setState(() {
                                _selectedLanguageCode = lang.code;
                              }),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  decoration: BoxDecoration(
                    color: AppColors.bottomNav.withValues(alpha: 0.92),
                    border: const Border(
                      top: BorderSide(color: AppColors.borderSubtle),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Text(
                            '${selectedCountry.flag} ${selectedCountry.name}',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.emeraldBright,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6),
                            child: Text('•', style: AppTextStyles.caption),
                          ),
                          Expanded(
                            child: Text(
                              selectedLanguage.nativeName ==
                                      selectedLanguage.name
                                  ? 'Subtitles: ${selectedLanguage.name}'
                                  : 'Subtitles: ${selectedLanguage.name} (${selectedLanguage.nativeName})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.goldBright,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _finishOnboarding,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.emeraldBright,
                            foregroundColor: AppColors.onAccent,
                            minimumSize: const Size.fromHeight(50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Continue',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SetupSectionHeader extends StatelessWidget {
  const _SetupSectionHeader({
    required this.stepLabel,
    required this.actionLabel,
    required this.accentColor,
    required this.onActionTap,
  });

  final String stepLabel;
  final String actionLabel;
  final Color accentColor;
  final VoidCallback onActionTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            stepLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.sectionTitle,
          ),
        ),
        InkWell(
          onTap: onActionTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  actionLabel,
                  style: AppTextStyles.caption.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(Icons.chevron_right_rounded, size: 16, color: accentColor),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ChoiceChipCard extends StatelessWidget {
  const _ChoiceChipCard({
    this.leading,
    required this.title,
    required this.selected,
    required this.accentColor,
    required this.onTap,
    this.badgeText,
  });

  final String? leading;
  final String title;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? accentColor.withValues(alpha: 0.14)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? accentColor : AppColors.border,
            width: selected ? 1.3 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leading != null) ...[
              Text(leading!, style: const TextStyle(fontSize: 16)),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: selected ? accentColor : AppColors.textPrimary,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
            if (badgeText != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.red.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badgeText!,
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: AppColors.redBright,
                  ),
                ),
              ),
            ],
            if (selected) ...[
              const SizedBox(width: 6),
              Icon(Icons.check_circle_rounded, size: 15, color: accentColor),
            ],
          ],
        ),
      ),
    );
  }
}
