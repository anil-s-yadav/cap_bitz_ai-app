import 'package:equatable/equatable.dart';

/// Represents a selectable country/region during onboarding and in Settings.
class CountryOption extends Equatable {
  const CountryOption({
    required this.code,
    required this.name,
    required this.flag,
    required this.recommendedLanguageCode,
    this.regionHint,
    this.isPinned = false,
  });

  final String code;
  final String name;
  final String flag;
  final String recommendedLanguageCode;
  final String? regionHint;
  final bool isPinned;

  @override
  List<Object?> get props => [
    code,
    name,
    flag,
    recommendedLanguageCode,
    regionHint,
    isPinned,
  ];
}
