import '../../domain/entities/country_option.dart';

/// Supported countries/regions with pinned quick picks and smart language defaults.
abstract final class SupportedCountries {
  static const List<CountryOption> pinned = [
    CountryOption(
      code: 'IN',
      name: 'India',
      flag: '🇮🇳',
      recommendedLanguageCode: 'hi',
      regionHint: 'Hindi & 10+ Indic languages',
      isPinned: true,
    ),
    CountryOption(
      code: 'US',
      name: 'United States',
      flag: '🇺🇸',
      recommendedLanguageCode: 'en',
      regionHint: 'English & Spanish',
      isPinned: true,
    ),
    CountryOption(
      code: 'GB',
      name: 'United Kingdom',
      flag: '🇬🇧',
      recommendedLanguageCode: 'en',
      regionHint: 'English',
      isPinned: true,
    ),
    CountryOption(
      code: 'AE',
      name: 'UAE',
      flag: '🇦🇪',
      recommendedLanguageCode: 'ar',
      regionHint: 'Arabic & English',
      isPinned: true,
    ),
    CountryOption(
      code: 'CA',
      name: 'Canada',
      flag: '🇨🇦',
      recommendedLanguageCode: 'en',
      regionHint: 'English & French',
      isPinned: true,
    ),
    CountryOption(
      code: 'AU',
      name: 'Australia',
      flag: '🇦🇺',
      recommendedLanguageCode: 'en',
      regionHint: 'English',
      isPinned: true,
    ),
    CountryOption(
      code: 'SG',
      name: 'Singapore',
      flag: '🇸🇬',
      recommendedLanguageCode: 'en',
      regionHint: 'English, Tamil & Mandarin',
      isPinned: true,
    ),
    CountryOption(
      code: 'DE',
      name: 'Germany',
      flag: '🇩🇪',
      recommendedLanguageCode: 'de',
      regionHint: 'German',
      isPinned: true,
    ),
  ];

  static const List<CountryOption> all = [
    ...pinned,
    CountryOption(
      code: 'FR',
      name: 'France',
      flag: '🇫🇷',
      recommendedLanguageCode: 'fr',
      regionHint: 'French',
    ),
    CountryOption(
      code: 'ES',
      name: 'Spain',
      flag: '🇪🇸',
      recommendedLanguageCode: 'es',
      regionHint: 'Spanish',
    ),
    CountryOption(
      code: 'BR',
      name: 'Brazil',
      flag: '🇧🇷',
      recommendedLanguageCode: 'pt',
      regionHint: 'Portuguese',
    ),
    CountryOption(
      code: 'JP',
      name: 'Japan',
      flag: '🇯🇵',
      recommendedLanguageCode: 'ja',
      regionHint: 'Japanese',
    ),
    CountryOption(
      code: 'KR',
      name: 'South Korea',
      flag: '🇰🇷',
      recommendedLanguageCode: 'ko',
      regionHint: 'Korean',
    ),
    CountryOption(
      code: 'ID',
      name: 'Indonesia',
      flag: '🇮🇩',
      recommendedLanguageCode: 'id',
      regionHint: 'Indonesian',
    ),
    CountryOption(
      code: 'SA',
      name: 'Saudi Arabia',
      flag: '🇸🇦',
      recommendedLanguageCode: 'ar',
      regionHint: 'Arabic',
    ),
    CountryOption(
      code: 'IT',
      name: 'Italy',
      flag: '🇮🇹',
      recommendedLanguageCode: 'it',
      regionHint: 'Italian',
    ),
    CountryOption(
      code: 'MX',
      name: 'Mexico',
      flag: '🇲🇽',
      recommendedLanguageCode: 'es',
      regionHint: 'Spanish',
    ),
    CountryOption(
      code: 'BD',
      name: 'Bangladesh',
      flag: '🇧🇩',
      recommendedLanguageCode: 'bn',
      regionHint: 'Bengali',
    ),
    CountryOption(
      code: 'NP',
      name: 'Nepal',
      flag: '🇳🇵',
      recommendedLanguageCode: 'ne',
      regionHint: 'Nepali & Hindi',
    ),
    CountryOption(
      code: 'LK',
      name: 'Sri Lanka',
      flag: '🇱🇰',
      recommendedLanguageCode: 'ta',
      regionHint: 'Tamil & Sinhala',
    ),
    CountryOption(
      code: 'MY',
      name: 'Malaysia',
      flag: '🇲🇾',
      recommendedLanguageCode: 'ms',
      regionHint: 'Malay & English',
    ),
    CountryOption(
      code: 'PH',
      name: 'Philippines',
      flag: '🇵🇭',
      recommendedLanguageCode: 'tl',
      regionHint: 'Tagalog & English',
    ),
    CountryOption(
      code: 'TH',
      name: 'Thailand',
      flag: '🇹🇭',
      recommendedLanguageCode: 'th',
      regionHint: 'Thai',
    ),
    CountryOption(
      code: 'VN',
      name: 'Vietnam',
      flag: '🇻🇳',
      recommendedLanguageCode: 'vi',
      regionHint: 'Vietnamese',
    ),
    CountryOption(
      code: 'TR',
      name: 'Turkey',
      flag: '🇹🇷',
      recommendedLanguageCode: 'tr',
      regionHint: 'Turkish',
    ),
    CountryOption(
      code: 'NL',
      name: 'Netherlands',
      flag: '🇳🇱',
      recommendedLanguageCode: 'nl',
      regionHint: 'Dutch',
    ),
    CountryOption(
      code: 'PL',
      name: 'Poland',
      flag: '🇵🇱',
      recommendedLanguageCode: 'pl',
      regionHint: 'Polish',
    ),
    CountryOption(
      code: 'ZA',
      name: 'South Africa',
      flag: '🇿🇦',
      recommendedLanguageCode: 'en',
      regionHint: 'English & Afrikaans',
    ),
    CountryOption(
      code: 'NG',
      name: 'Nigeria',
      flag: '🇳🇬',
      recommendedLanguageCode: 'en',
      regionHint: 'English & Yoruba',
    ),
  ];

  static CountryOption byCode(String code) {
    final normalized = code.toUpperCase();
    for (final country in all) {
      if (country.code == normalized) return country;
    }
    return all.first;
  }
}
