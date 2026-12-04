import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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
    this.credits = 25,
    this.dailyDepositAmount = 10,
    this.dailyDepositClaimedToday = true,
    this.trialDaysRemaining = 30,
    this.isProSubscribed = false,
    this.notifications = const [
      AppNotificationItem(
        id: 'n1',
        title: '+10 Daily Credits Deposited',
        subtitle:
            'Your fixed daily credit reward has been added to your wallet.',
        timeLabel: 'Today',
      ),
      AppNotificationItem(
        id: 'n2',
        title: '1-Month Free Pro Access Active',
        subtitle:
            'All paid AI speech models are unlocked free for your first 30 days.',
        timeLabel: '2h ago',
      ),
      AppNotificationItem(
        id: 'n3',
        title: 'Pro Indic Models Ready',
        subtitle:
            'Try Small Q5 & Studio Medium Q5 for mixed Hindi & regional reels.',
        timeLabel: '1d ago',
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
  bool get hasPaidModelAccess => isProSubscribed || hasTrialAccess;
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
  CreditsBloc() : super(const CreditsState()) {
    on<SpendCreditsRequested>(_onSpend);
    on<ClaimDailyDepositRequested>(_onClaimDaily);
    on<ClaimBonusAdCreditsRequested>(_onClaimAdBonus);
    on<ToggleTrialSimulationRequested>(_onToggleTrial);
    on<ActivateProPlanRequested>(_onActivatePro);
    on<MarkNotificationsReadRequested>(_onMarkRead);
  }

  void _onSpend(SpendCreditsRequested event, Emitter<CreditsState> emit) {
    if (state.isProSubscribed) return;
    final remaining = (state.credits - event.amount).clamp(0, 99999);
    emit(state.copyWith(credits: remaining));
  }

  void _onClaimDaily(
    ClaimDailyDepositRequested event,
    Emitter<CreditsState> emit,
  ) {
    final added = state.dailyDepositAmount;
    final nextNotifications = [
      AppNotificationItem(
        id: 'n_${DateTime.now().millisecondsSinceEpoch}',
        title: '+$added Daily Credits Deposited',
        subtitle: 'Fixed daily credit deposit added to your balance.',
        timeLabel: 'Just now',
      ),
      ...state.notifications,
    ];
    emit(
      state.copyWith(
        credits: state.credits + added,
        dailyDepositClaimedToday: true,
        notifications: nextNotifications,
      ),
    );
  }

  void _onClaimAdBonus(
    ClaimBonusAdCreditsRequested event,
    Emitter<CreditsState> emit,
  ) {
    emit(state.copyWith(credits: state.credits + 5));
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
    emit(state.copyWith(isProSubscribed: true, credits: state.credits + 100));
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
