import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/datasources/app_preferences.dart';

class NavigationState extends Equatable {
  const NavigationState({
    this.tabIndex = 0,
    this.showCountryLanguageGate = true,
    this.showOnboardingGate = false,
  });

  final int tabIndex;
  final bool showCountryLanguageGate;
  final bool showOnboardingGate;

  NavigationState copyWith({
    int? tabIndex,
    bool? showCountryLanguageGate,
    bool? showOnboardingGate,
  }) {
    return NavigationState(
      tabIndex: tabIndex ?? this.tabIndex,
      showCountryLanguageGate:
          showCountryLanguageGate ?? this.showCountryLanguageGate,
      showOnboardingGate: showOnboardingGate ?? this.showOnboardingGate,
    );
  }

  @override
  List<Object?> get props => [
    tabIndex,
    showCountryLanguageGate,
    showOnboardingGate,
  ];
}

class NavigationCubit extends Cubit<NavigationState> {
  NavigationCubit({AppPreferences? preferences})
    : _preferences = preferences,
      super(
        NavigationState(
          showCountryLanguageGate:
              !(preferences?.hasCompletedFirstLaunch ?? false),
        ),
      );

  final AppPreferences? _preferences;

  void selectTab(int index) => emit(state.copyWith(tabIndex: index));

  void showCountryLanguageSetup(bool show) =>
      emit(state.copyWith(showCountryLanguageGate: show));

  Future<void> completeCountryLanguageSetup({
    bool requiresModelDownload = false,
  }) async {
    await _preferences?.setCompletedFirstLaunch(true);
    emit(
      state.copyWith(
        showCountryLanguageGate: false,
        showOnboardingGate: requiresModelDownload,
      ),
    );
  }

  void showFirstLaunchOnboarding(bool show) =>
      emit(state.copyWith(showOnboardingGate: show));
}
