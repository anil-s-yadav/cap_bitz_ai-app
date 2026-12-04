import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_constants.dart';
import '../../../data/datasources/app_preferences.dart';
import '../../../domain/entities/caption_style_config.dart';
import '../../../domain/entities/whisper_language.dart';

sealed class SettingsEvent extends Equatable {
  const SettingsEvent();

  @override
  List<Object?> get props => [];
}

final class DefaultCountryChanged extends SettingsEvent {
  const DefaultCountryChanged(this.countryCode);
  final String countryCode;

  @override
  List<Object?> get props => [countryCode];
}

final class DefaultLanguageChanged extends SettingsEvent {
  const DefaultLanguageChanged(this.languageCode);
  final String languageCode;

  @override
  List<Object?> get props => [languageCode];
}

final class DefaultDensityChanged extends SettingsEvent {
  const DefaultDensityChanged(this.density);
  final CaptionDensity density;

  @override
  List<Object?> get props => [density];
}

final class DefaultResolutionChanged extends SettingsEvent {
  const DefaultResolutionChanged(this.resolution);
  final ExportResolution resolution;

  @override
  List<Object?> get props => [resolution];
}

final class ClearCacheRequested extends SettingsEvent {
  const ClearCacheRequested();
}

class SettingsState extends Equatable {
  const SettingsState({
    this.countryCode = 'IN',
    this.defaultLanguageCode = 'auto',
    this.defaultDensity = CaptionDensity.shortFormReels,
    this.defaultResolution = ExportResolution.p1080,
    this.cacheSizeMb = AppConstants.mockInitialCacheMb,
  });

  final String countryCode;
  final String defaultLanguageCode;
  final CaptionDensity defaultDensity;
  final ExportResolution defaultResolution;
  final double cacheSizeMb;

  SettingsState copyWith({
    String? countryCode,
    String? defaultLanguageCode,
    CaptionDensity? defaultDensity,
    ExportResolution? defaultResolution,
    double? cacheSizeMb,
  }) {
    return SettingsState(
      countryCode: countryCode ?? this.countryCode,
      defaultLanguageCode: defaultLanguageCode ?? this.defaultLanguageCode,
      defaultDensity: defaultDensity ?? this.defaultDensity,
      defaultResolution: defaultResolution ?? this.defaultResolution,
      cacheSizeMb: cacheSizeMb ?? this.cacheSizeMb,
    );
  }

  @override
  List<Object?> get props => [
    countryCode,
    defaultLanguageCode,
    defaultDensity,
    defaultResolution,
    cacheSizeMb,
  ];
}

class SettingsBloc extends Bloc<SettingsEvent, SettingsState> {
  SettingsBloc({AppPreferences? preferences})
    : _preferences = preferences,
      super(
        SettingsState(
          countryCode: preferences?.countryCode ?? 'IN',
          defaultLanguageCode: preferences?.defaultLanguageCode ?? 'auto',
          defaultDensity:
              preferences?.defaultDensity ?? CaptionDensity.shortFormReels,
          defaultResolution:
              preferences?.defaultResolution ?? ExportResolution.p1080,
        ),
      ) {
    on<DefaultCountryChanged>((e, emit) async {
      await _preferences?.setCountryCode(e.countryCode);
      emit(state.copyWith(countryCode: e.countryCode));
    });
    on<DefaultLanguageChanged>((e, emit) async {
      await _preferences?.setDefaultLanguageCode(e.languageCode);
      emit(state.copyWith(defaultLanguageCode: e.languageCode));
    });
    on<DefaultDensityChanged>((e, emit) async {
      await _preferences?.setDefaultDensity(e.density);
      emit(state.copyWith(defaultDensity: e.density));
    });
    on<DefaultResolutionChanged>((e, emit) async {
      await _preferences?.setDefaultResolution(e.resolution);
      emit(state.copyWith(defaultResolution: e.resolution));
    });
    on<ClearCacheRequested>(
      (e, emit) => emit(state.copyWith(cacheSizeMb: 0.0)),
    );
  }

  final AppPreferences? _preferences;
}
