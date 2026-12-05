import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/token_cost_policy.dart';
import '../../../data/datasources/app_preferences.dart';

class AppNotificationItem extends Equatable {
  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.timeLabel,
    this.isRead = false,
  });

  final String id;
  final String title;
  final String subtitle;
  final String timeLabel;
  final bool isRead;

  AppNotificationItem copyWith({bool? isRead}) {
    return AppNotificationItem(
      id: id,
      title: title,
      subtitle: subtitle,
      timeLabel: timeLabel,
      isRead: isRead ?? this.isRead,
    );
  }

  @override
  List<Object?> get props => [id, title, subtitle, timeLabel, isRead];
}

sealed class CreditsEvent extends Equatable {
  const CreditsEvent();

  @override
  List<Object?> get props => [];
}

final class SpendCreditsRequested extends CreditsEvent {
  const SpendCreditsRequested(this.amount);
  final int amount;

  @override
  List<Object?> get props => [amount];
}

final class RefundCreditsRequested extends CreditsEvent {
  const RefundCreditsRequested(this.amount);
  final int amount;

  @override
  List<Object?> get props => [amount];
}

final class ClaimDailyDepositRequested extends CreditsEvent {
  const ClaimDailyDepositRequested();
}

final class ClaimBonusAdCreditsRequested extends CreditsEvent {
  const ClaimBonusAdCreditsRequested();
}

final class ToggleTrialSimulationRequested extends CreditsEvent {
  const ToggleTrialSimulationRequested();
}

final class ActivateProPlanRequested extends CreditsEvent {
  const ActivateProPlanRequested();
}

final class MarkNotificationsReadRequested extends CreditsEvent {
  const MarkNotificationsReadRequested();
}

class CreditsState extends Equatable {
  const CreditsState({
    this.credits = AppConstants.starterFreeTokens,
    this.dailyDepositAmount = AppConstants.dailyCreditDeposit,
    this.dailyDepositClaimedToday = true,
    this.trialDaysRemaining = 30,
    this.isProSubscribed = false,
    this.notifications = const [
      AppNotificationItem(
        id: 'n1',
        title: '1-Month Free Pro Trial Active',
        subtitle:
            'Enjoy unlimited AI captions & all Pro models free for your first 30 days.',
        timeLabel: 'Today',
      ),
      AppNotificationItem(
        id: 'n2',
        title: '20 Free Tokens Ready After Trial',
        subtitle:
            'Once your 30-day Pro trial ends, you start with 20 free tokens plus +10 daily.',
        timeLabel: 'Today',
      ),
      AppNotificationItem(
        id: 'n3',
        title: 'Pro Indic Models Ready',
        subtitle:
            'Try Small Q5 & Studio Medium Q5 for mixed Hindi & regional reels.',
        timeLabel: 'Info',
        isRead: true,
      ),
    ],
  });

  final int credits;
  final int dailyDepositAmount;
  final bool dailyDepositClaimedToday;
  final int trialDaysRemaining;
  final bool isProSubscribed;
  final List<AppNotificationItem> notifications;

  bool get hasTrialAccess => trialDaysRemaining > 0;
  bool get isProTrialActive => !isProSubscribed && hasTrialAccess;
  bool get isProActive => isProSubscribed || hasTrialAccess;
  bool get hasPaidModelAccess => isProActive;
  int get unreadCount => notifications.where((n) => !n.isRead).length;

  CreditsState copyWith({
    int? credits,
    int? dailyDepositAmount,
    bool? dailyDepositClaimedToday,
    int? trialDaysRemaining,
    bool? isProSubscribed,
    List<AppNotificationItem>? notifications,
  }) {
    return CreditsState(
      credits: credits ?? this.credits,
      dailyDepositAmount: dailyDepositAmount ?? this.dailyDepositAmount,
      dailyDepositClaimedToday:
          dailyDepositClaimedToday ?? this.dailyDepositClaimedToday,
      trialDaysRemaining: trialDaysRemaining ?? this.trialDaysRemaining,
      isProSubscribed: isProSubscribed ?? this.isProSubscribed,
      notifications: notifications ?? this.notifications,
    );
  }

  @override
  List<Object?> get props => [
    credits,
    dailyDepositAmount,
    dailyDepositClaimedToday,
    trialDaysRemaining,
    isProSubscribed,
    notifications,
  ];
}

class CreditsBloc extends Bloc<CreditsEvent, CreditsState> {
  CreditsBloc({AppPreferences? preferences, DateTime Function()? clock})
    : _preferences = preferences,
      _clock = clock ?? DateTime.now,
      super(_initialState(preferences, clock ?? DateTime.now)) {
    on<SpendCreditsRequested>(_onSpend);
    on<RefundCreditsRequested>(_onRefund);
    on<ClaimDailyDepositRequested>(_onClaimDaily);
    on<ClaimBonusAdCreditsRequested>(_onClaimAdBonus);
    on<ToggleTrialSimulationRequested>(_onToggleTrial);
    on<ActivateProPlanRequested>(_onActivatePro);
    on<MarkNotificationsReadRequested>(_onMarkRead);
  }

  final AppPreferences? _preferences;
  final DateTime Function() _clock;

  static String _dayKey(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d';
  }

  static CreditsState _initialState(
    AppPreferences? prefs,
    DateTime Function() clock,
  ) {
    if (prefs == null) {
      return const CreditsState();
    }

    final now = clock();
    final todayKey = _dayKey(now);

    var firstInstallMs = prefs.firstInstallMs;
    if (firstInstallMs == null) {
      firstInstallMs = now.millisecondsSinceEpoch;
      unawaited(prefs.setFirstInstallMs(firstInstallMs));
    }
    final installDay = DateTime.fromMillisecondsSinceEpoch(firstInstallMs);
    final elapsedDays = DateTime(now.year, now.month, now.day)
        .difference(DateTime(installDay.year, installDay.month, installDay.day))
        .inDays;
    final trialDaysRemaining = (30 - elapsedDays).clamp(0, 30);

    final isPro = prefs.isProSubscribed;
    final savedCredits = prefs.creditsBalance;
    final lastDay = prefs.lastDailyDepositDate;
    final baseNotifications = const CreditsState().notifications;

    if (savedCredits == null) {
      const starter = AppConstants.starterFreeTokens;
      unawaited(prefs.setCreditsBalance(starter));
      unawaited(prefs.setLastDailyDepositDate(todayKey));
      return CreditsState(
        credits: starter,
        trialDaysRemaining: trialDaysRemaining,
        isProSubscribed: isPro,
        notifications: baseNotifications,
      );
    }

    var currentCredits = savedCredits;
    var notifications = baseNotifications;
    if (isPro || trialDaysRemaining > 0) {
      // Keep daily date current during Pro/Trial so unused daily deposits do
      // not stockpile before token billing begins after trial expiry.
      if (lastDay != todayKey) {
        unawaited(prefs.setLastDailyDepositDate(todayKey));
      }
    } else if (lastDay != todayKey) {
      currentCredits += AppConstants.dailyCreditDeposit;
      unawaited(prefs.setCreditsBalance(currentCredits));
      unawaited(prefs.setLastDailyDepositDate(todayKey));
      notifications = [
        AppNotificationItem(
          id: 'daily_$todayKey',
          title: '+${AppConstants.dailyCreditDeposit} Daily Tokens Deposited',
          subtitle:
              'Your daily free token refill has been added to your wallet.',
          timeLabel: 'Today',
        ),
        ...baseNotifications,
      ];
    }

    return CreditsState(
      credits: currentCredits,
      dailyDepositClaimedToday: true,
      trialDaysRemaining: trialDaysRemaining,
      isProSubscribed: isPro,
      notifications: notifications,
    );
  }

  void _onSpend(SpendCreditsRequested event, Emitter<CreditsState> emit) {
    if (state.isProActive || event.amount <= 0) return;
    if (state.credits < event.amount) return;
    final remaining = (state.credits - event.amount).clamp(0, 99999);
    final prefs = _preferences;
    if (prefs != null) unawaited(prefs.setCreditsBalance(remaining));
    emit(state.copyWith(credits: remaining));
  }

  void _onRefund(RefundCreditsRequested event, Emitter<CreditsState> emit) {
    if (state.isProActive || event.amount <= 0) return;
    final restored = (state.credits + event.amount).clamp(0, 99999);
    final prefs = _preferences;
    if (prefs != null) unawaited(prefs.setCreditsBalance(restored));
    emit(state.copyWith(credits: restored));
  }

  void _onClaimDaily(
    ClaimDailyDepositRequested event,
    Emitter<CreditsState> emit,
  ) {
    final todayKey = _dayKey(_clock());
    final added = state.dailyDepositAmount;
    final updated = state.credits + added;
    final prefs = _preferences;
    if (prefs != null) {
      unawaited(prefs.setCreditsBalance(updated));
      unawaited(prefs.setLastDailyDepositDate(todayKey));
    }
    final nextNotifications = [
      AppNotificationItem(
        id: 'n_${DateTime.now().millisecondsSinceEpoch}',
        title: '+$added Daily Tokens Deposited',
        subtitle: 'Daily free token deposit added to your balance.',
        timeLabel: 'Just now',
      ),
      ...state.notifications,
    ];
    emit(
      state.copyWith(
        credits: updated,
        dailyDepositClaimedToday: true,
        notifications: nextNotifications,
      ),
    );
  }

  void _onClaimAdBonus(
    ClaimBonusAdCreditsRequested event,
    Emitter<CreditsState> emit,
  ) {
    if (state.isProActive) return;
    final updated = state.credits + TokenCostPolicy.watchAdRewardTokens;
    final prefs = _preferences;
    if (prefs != null) unawaited(prefs.setCreditsBalance(updated));
    emit(state.copyWith(credits: updated));
  }

  void _onToggleTrial(
    ToggleTrialSimulationRequested event,
    Emitter<CreditsState> emit,
  ) {
    final nextDays = state.trialDaysRemaining > 0 ? 0 : 30;
    emit(state.copyWith(trialDaysRemaining: nextDays));
  }

  void _onActivatePro(
    ActivateProPlanRequested event,
    Emitter<CreditsState> emit,
  ) {
    final prefs = _preferences;
    if (prefs != null) unawaited(prefs.setProSubscribed(true));
    emit(state.copyWith(isProSubscribed: true));
  }

  void _onMarkRead(
    MarkNotificationsReadRequested event,
    Emitter<CreditsState> emit,
  ) {
    emit(
      state.copyWith(
        notifications: [
          for (final item in state.notifications) item.copyWith(isRead: true),
        ],
      ),
    );
  }
}
