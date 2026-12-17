import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/token_cost_policy.dart';
import '../../../data/datasources/ad_service.dart';
import '../../../data/datasources/app_preferences.dart';
import '../../../data/datasources/auth_service.dart';
import '../../../data/datasources/billing_service.dart';
import '../../../data/datasources/cloud_wallet_service.dart';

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

final class SyncWalletRequested extends CreditsEvent {
  const SyncWalletRequested({this.forceRemote = true});
  final bool forceRemote;

  @override
  List<Object?> get props => [forceRemote];
}

final class WalletSnapshotReceived extends CreditsEvent {
  const WalletSnapshotReceived(this.snapshot);
  final WalletSnapshotData snapshot;

  @override
  List<Object?> get props => [snapshot];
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

final class PurchaseProductRequested extends CreditsEvent {
  const PurchaseProductRequested(this.productId);
  final String productId;

  @override
  List<Object?> get props => [productId];
}

final class RestorePurchasesRequested extends CreditsEvent {
  const RestorePurchasesRequested();
}

final class BillingEventReceived extends CreditsEvent {
  const BillingEventReceived(this.event);
  final BillingUpdateEvent event;

  @override
  List<Object?> get props => [event];
}

final class ClearStatusMessageRequested extends CreditsEvent {
  const ClearStatusMessageRequested();
}

final class ActivateProPlanRequested extends CreditsEvent {
  const ActivateProPlanRequested({this.planId});
  final String? planId;

  @override
  List<Object?> get props => [planId];
}

final class MarkNotificationsReadRequested extends CreditsEvent {
  const MarkNotificationsReadRequested();
}

class CreditsState extends Equatable {
  const CreditsState({
    this.credits = AppConstants.starterFreeTokens,
    this.dailyDepositAmount = AppConstants.dailyCreditDeposit,
    this.dailyDepositClaimedToday = true,
    this.isProSubscribed = false,
    this.proPlanId,
    this.adsWatchedToday = 0,
    this.maxDailyAds = TokenCostPolicy.maxDailyRewardedAds,
    this.isSyncing = false,
    this.isWatchingAd = false,
    this.isPurchasing = false,
    this.statusMessage,
    this.statusIsError = false,
    this.notifications = const [
      AppNotificationItem(
        id: 'n1',
        title: '20 Free Starter Tokens Ready',
        subtitle:
            'Generate & style Bitz AI captions right away + earn +10 free tokens daily.',
        timeLabel: 'Today',
      ),
      AppNotificationItem(
        id: 'n2',
        title: 'Earn +5 Tokens Per Rewarded Ad',
        subtitle:
            'Watch a short video ad anytime for instant +5 bonus tokens, or go Pro for ad-free Unlimited.',
        timeLabel: 'Info',
      ),
    ],
  });

  final int credits;
  final int dailyDepositAmount;
  final bool dailyDepositClaimedToday;
  final bool isProSubscribed;
  final String? proPlanId;
  final int adsWatchedToday;
  final int maxDailyAds;
  final bool isSyncing;
  final bool isWatchingAd;
  final bool isPurchasing;
  final String? statusMessage;
  final bool statusIsError;
  final List<AppNotificationItem> notifications;

  // Phase 3 policy: NO cardless 30-day unlimited bypass on install;
  // Pro entitlement requires verified Play Billing subscription.
  bool get isProActive => isProSubscribed;
  bool get hasPaidModelAccess => isProActive;
  int get remainingAdsToday => (maxDailyAds - adsWatchedToday).clamp(0, 99);
  int get unreadCount => notifications.where((n) => !n.isRead).length;

  CreditsState copyWith({
    int? credits,
    int? dailyDepositAmount,
    bool? dailyDepositClaimedToday,
    bool? isProSubscribed,
    String? proPlanId,
    bool clearProPlan = false,
    int? adsWatchedToday,
    int? maxDailyAds,
    bool? isSyncing,
    bool? isWatchingAd,
    bool? isPurchasing,
    String? statusMessage,
    bool clearStatusMessage = false,
    bool? statusIsError,
    List<AppNotificationItem>? notifications,
  }) {
    return CreditsState(
      credits: credits ?? this.credits,
      dailyDepositAmount: dailyDepositAmount ?? this.dailyDepositAmount,
      dailyDepositClaimedToday:
          dailyDepositClaimedToday ?? this.dailyDepositClaimedToday,
      isProSubscribed: isProSubscribed ?? this.isProSubscribed,
      proPlanId: clearProPlan ? null : (proPlanId ?? this.proPlanId),
      adsWatchedToday: adsWatchedToday ?? this.adsWatchedToday,
      maxDailyAds: maxDailyAds ?? this.maxDailyAds,
      isSyncing: isSyncing ?? this.isSyncing,
      isWatchingAd: isWatchingAd ?? this.isWatchingAd,
      isPurchasing: isPurchasing ?? this.isPurchasing,
      statusMessage: clearStatusMessage
          ? null
          : (statusMessage ?? this.statusMessage),
      statusIsError: statusIsError ?? this.statusIsError,
      notifications: notifications ?? this.notifications,
    );
  }

  @override
  List<Object?> get props => [
    credits,
    dailyDepositAmount,
    dailyDepositClaimedToday,
    isProSubscribed,
    proPlanId,
    adsWatchedToday,
    maxDailyAds,
    isSyncing,
    isWatchingAd,
    isPurchasing,
    statusMessage,
    statusIsError,
    notifications,
  ];
}

class CreditsBloc extends Bloc<CreditsEvent, CreditsState> {
  CreditsBloc({
    AppPreferences? preferences,
    this._walletService,
    this._adService,
    this._billingService,
    this._authService,
    DateTime Function()? clock,
  }) : _preferences = preferences,
       _clock = clock ?? DateTime.now,
       super(_initialState(preferences, clock ?? DateTime.now)) {
    on<SyncWalletRequested>(_onSyncWallet);
    on<WalletSnapshotReceived>(_onWalletSnapshotReceived);
    on<SpendCreditsRequested>(_onSpend);
    on<RefundCreditsRequested>(_onRefund);
    on<ClaimDailyDepositRequested>(_onClaimDaily);
    on<ClaimBonusAdCreditsRequested>(_onClaimAdBonus);
    on<PurchaseProductRequested>(_onPurchaseProduct);
    on<RestorePurchasesRequested>(_onRestorePurchases);
    on<BillingEventReceived>(_onBillingEvent);
    on<ClearStatusMessageRequested>(
      (_, emit) =>
          emit(state.copyWith(clearStatusMessage: true, statusIsError: false)),
    );
    on<ActivateProPlanRequested>(_onActivatePro);
    on<MarkNotificationsReadRequested>(_onMarkRead);

    _billingSub = _billingService?.updates.listen(
      (event) => add(BillingEventReceived(event)),
    );
    if (_authService != null) {
      _authSub = _authService.authStateChanges.listen((user) {
        if (user != null) {
          add(const SyncWalletRequested());
        } else {
          _walletDocSub?.cancel();
          _walletDocSub = null;
        }
      });
      if (_authService.currentUser != null) {
        add(const SyncWalletRequested());
      }
    }
  }

  final AppPreferences? _preferences;
  final WalletService? _walletService;
  final AdService? _adService;
  final BillingService? _billingService;
  final AuthService? _authService;
  final DateTime Function() _clock;

  StreamSubscription<WalletSnapshotData?>? _walletDocSub;
  StreamSubscription<BillingUpdateEvent>? _billingSub;
  StreamSubscription<AuthUserInfo?>? _authSub;

  @override
  Future<void> close() async {
    await _walletDocSub?.cancel();
    await _billingSub?.cancel();
    await _authSub?.cancel();
    return super.close();
  }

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
        isProSubscribed: isPro,
        notifications: baseNotifications,
      );
    }

    var currentCredits = savedCredits;
    var notifications = baseNotifications;
    if (!isPro && lastDay != todayKey) {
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
    } else if (lastDay != todayKey) {
      unawaited(prefs.setLastDailyDepositDate(todayKey));
    }

    return CreditsState(
      credits: currentCredits,
      dailyDepositClaimedToday: true,
      isProSubscribed: isPro,
      notifications: notifications,
    );
  }

  void _applySnapshotToCache(WalletSnapshotData snap) {
    final prefs = _preferences;
    if (prefs == null) return;
    unawaited(prefs.setCreditsBalance(snap.credits));
    unawaited(prefs.setProSubscribed(snap.isProSubscribed));
  }

  Future<void> _onSyncWallet(
    SyncWalletRequested event,
    Emitter<CreditsState> emit,
  ) async {
    final wallet = _walletService;
    final user = _authService?.currentUser;
    if (wallet == null || user == null) return;

    await _walletDocSub?.cancel();
    _walletDocSub = wallet.watchUserWallet(user.uid).listen((snap) {
      if (snap != null) add(WalletSnapshotReceived(snap));
    });

    if (!event.forceRemote) return;
    emit(state.copyWith(isSyncing: true));
    try {
      final snap = await wallet.syncWallet();
      _applySnapshotToCache(snap);
      var notifications = state.notifications;
      if (snap.dailyCreditedToday) {
        final key = _dayKey(_clock());
        notifications = [
          AppNotificationItem(
            id: 'daily_srv_$key',
            title: '+${snap.dailyDepositAmount} Daily Tokens Deposited',
            subtitle:
                'Daily free refill synced from your CapBitz cloud wallet.',
            timeLabel: 'Today',
          ),
          ...notifications.where((n) => n.id != 'daily_srv_$key'),
        ];
      }
      emit(
        state.copyWith(
          credits: snap.credits,
          dailyDepositAmount: snap.dailyDepositAmount,
          dailyDepositClaimedToday: snap.dailyDepositClaimedToday,
          isProSubscribed: snap.isProSubscribed,
          proPlanId: snap.proPlanId,
          clearProPlan: !snap.isProSubscribed,
          adsWatchedToday: snap.adsWatchedToday,
          maxDailyAds: snap.maxDailyAds,
          isSyncing: false,
          notifications: notifications,
        ),
      );
    } catch (_) {
      emit(state.copyWith(isSyncing: false));
    }
  }

  void _onWalletSnapshotReceived(
    WalletSnapshotReceived event,
    Emitter<CreditsState> emit,
  ) {
    final snap = event.snapshot;
    _applySnapshotToCache(snap);
    emit(
      state.copyWith(
        credits: snap.credits,
        dailyDepositAmount: snap.dailyDepositAmount,
        dailyDepositClaimedToday: snap.dailyDepositClaimedToday,
        isProSubscribed: snap.isProSubscribed,
        proPlanId: snap.proPlanId,
        clearProPlan: !snap.isProSubscribed,
        adsWatchedToday: snap.adsWatchedToday,
        maxDailyAds: snap.maxDailyAds,
        isSyncing: false,
      ),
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

  Future<void> _onClaimAdBonus(
    ClaimBonusAdCreditsRequested event,
    Emitter<CreditsState> emit,
  ) async {
    if (state.isProActive || state.isWatchingAd) return;

    if (state.remainingAdsToday <= 0) {
      emit(
        state.copyWith(
          statusMessage:
              'Daily rewarded ad limit reached (${state.maxDailyAds}/day). Try again tomorrow or upgrade to Pro.',
          statusIsError: true,
        ),
      );
      return;
    }

    final adService = _adService;
    final walletService = _walletService;

    if (adService == null) {
      final updated = state.credits + TokenCostPolicy.watchAdRewardTokens;
      final prefs = _preferences;
      if (prefs != null) unawaited(prefs.setCreditsBalance(updated));
      emit(
        state.copyWith(
          credits: updated,
          adsWatchedToday: state.adsWatchedToday + 1,
          statusMessage:
              '+${TokenCostPolicy.watchAdRewardTokens} bonus tokens added!',
          statusIsError: false,
        ),
      );
      return;
    }

    emit(state.copyWith(isWatchingAd: true, clearStatusMessage: true));
    try {
      final adOutcome = await adService.showRewardedAd();
      if (!adOutcome.rewarded || adOutcome.rewardSessionId == null) {
        emit(
          state.copyWith(
            isWatchingAd: false,
            statusMessage:
                adOutcome.message ??
                'Complete the video ad to earn +${TokenCostPolicy.watchAdRewardTokens} tokens.',
            statusIsError: true,
          ),
        );
        return;
      }

      if (walletService != null) {
        final granted = await walletService.grantAdReward(
          rewardSessionId: adOutcome.rewardSessionId!,
        );
        _applySnapshotToCache(granted.snapshot);
        emit(
          state.copyWith(
            isWatchingAd: false,
            credits: granted.snapshot.credits,
            adsWatchedToday: granted.snapshot.adsWatchedToday,
            maxDailyAds: granted.snapshot.maxDailyAds,
            statusMessage:
                '+${granted.rewardTokens} tokens added! (${granted.snapshot.credits} remaining)',
            statusIsError: false,
          ),
        );
      } else {
        final updated = state.credits + TokenCostPolicy.watchAdRewardTokens;
        final prefs = _preferences;
        if (prefs != null) unawaited(prefs.setCreditsBalance(updated));
        emit(
          state.copyWith(
            isWatchingAd: false,
            credits: updated,
            adsWatchedToday: state.adsWatchedToday + 1,
            statusMessage:
                '+${TokenCostPolicy.watchAdRewardTokens} tokens added! ($updated remaining)',
            statusIsError: false,
          ),
        );
      }
    } catch (e) {
      emit(
        state.copyWith(
          isWatchingAd: false,
          statusMessage: e.toString().replaceFirst('Bad state: ', ''),
          statusIsError: true,
        ),
      );
    }
  }

  Future<void> _onPurchaseProduct(
    PurchaseProductRequested event,
    Emitter<CreditsState> emit,
  ) async {
    final billing = _billingService;
    if (billing == null) {
      if (event.productId == AppConstants.iapTokens100Id) {
        final next = state.credits + AppConstants.tokensPack100Amount;
        final prefs = _preferences;
        if (prefs != null) unawaited(prefs.setCreditsBalance(next));
        emit(
          state.copyWith(
            credits: next,
            statusMessage:
                '+${AppConstants.tokensPack100Amount} tokens added to your wallet!',
            statusIsError: false,
          ),
        );
      } else {
        add(ActivateProPlanRequested(planId: event.productId));
      }
      return;
    }

    emit(state.copyWith(isPurchasing: true, clearStatusMessage: true));
    try {
      await billing.buyProduct(event.productId);
      // Wait for purchaseStream to resolve to purchased/canceled/error; stop spinner once launched.
      emit(state.copyWith(isPurchasing: false));
    } catch (e) {
      emit(
        state.copyWith(
          isPurchasing: false,
          statusMessage: e.toString().replaceFirst('Bad state: ', ''),
          statusIsError: true,
        ),
      );
    }
  }

  Future<void> _onRestorePurchases(
    RestorePurchasesRequested event,
    Emitter<CreditsState> emit,
  ) async {
    final billing = _billingService;
    if (billing == null) return;
    emit(state.copyWith(isPurchasing: true, clearStatusMessage: true));
    try {
      await billing.restorePurchases();
      emit(
        state.copyWith(
          isPurchasing: false,
          statusMessage: 'Checked Google Play for previous purchases.',
          statusIsError: false,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          isPurchasing: false,
          statusMessage: e.toString().replaceFirst('Bad state: ', ''),
          statusIsError: true,
        ),
      );
    }
  }

  void _onBillingEvent(BillingEventReceived event, Emitter<CreditsState> emit) {
    final u = event.event;
    final snap = u.walletSnapshot;
    if (snap != null) {
      _applySnapshotToCache(snap);
    }
    switch (u.status) {
      case BillingUpdateStatus.pending:
        emit(
          state.copyWith(
            isPurchasing: true,
            statusMessage: u.message,
            statusIsError: false,
          ),
        );
      case BillingUpdateStatus.canceled:
        emit(
          state.copyWith(
            isPurchasing: false,
            statusMessage: u.message,
            statusIsError: false,
          ),
        );
      case BillingUpdateStatus.error:
        emit(
          state.copyWith(
            isPurchasing: false,
            statusMessage: u.message,
            statusIsError: true,
          ),
        );
      case BillingUpdateStatus.purchased:
      case BillingUpdateStatus.restored:
        emit(
          state.copyWith(
            isPurchasing: false,
            credits: snap?.credits ?? state.credits,
            isProSubscribed: snap?.isProSubscribed ?? state.isProSubscribed,
            proPlanId: snap?.proPlanId ?? state.proPlanId,
            clearProPlan: !(snap?.isProSubscribed ?? state.isProSubscribed),
            statusMessage: u.message,
            statusIsError: false,
          ),
        );
    }
  }

  void _onActivatePro(
    ActivateProPlanRequested event,
    Emitter<CreditsState> emit,
  ) {
    final prefs = _preferences;
    if (prefs != null) unawaited(prefs.setProSubscribed(true));
    emit(
      state.copyWith(
        isProSubscribed: true,
        proPlanId: event.planId ?? AppConstants.iapProYearlyId,
        statusMessage: 'CapBitz Pro activated!',
        statusIsError: false,
      ),
    );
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
