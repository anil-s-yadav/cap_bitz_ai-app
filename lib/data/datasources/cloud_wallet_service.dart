import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/token_cost_policy.dart';

/// Server-synced snapshot of the signed-in Google user's Firestore wallet.
class WalletSnapshotData {
  const WalletSnapshotData({
    required this.credits,
    required this.dailyDepositAmount,
    required this.dailyDepositClaimedToday,
    required this.isProSubscribed,
    this.proPlanId,
    this.proExpiresAtMs,
    this.adsWatchedToday = 0,
    this.maxDailyAds = TokenCostPolicy.maxDailyRewardedAds,
    this.starterGranted = false,
    this.dailyCreditedToday = false,
  });

  final int credits;
  final int dailyDepositAmount;
  final bool dailyDepositClaimedToday;
  final bool isProSubscribed;
  final String? proPlanId;
  final int? proExpiresAtMs;
  final int adsWatchedToday;
  final int maxDailyAds;
  final bool starterGranted;
  final bool dailyCreditedToday;

  factory WalletSnapshotData.fromMap(Map<String, dynamic> map) {
    final expiresRaw = map['proExpiresAtMs'];
    final expiresMs = expiresRaw is num ? expiresRaw.toInt() : null;
    final proFlag = map['isProSubscribed'] == true;
    final stillActive =
        proFlag &&
        (expiresMs == null ||
            expiresMs > DateTime.now().millisecondsSinceEpoch);

    return WalletSnapshotData(
      credits: (map['credits'] as num?)?.toInt() ?? 0,
      dailyDepositAmount:
          (map['dailyDepositAmount'] as num?)?.toInt() ??
          AppConstants.dailyCreditDeposit,
      dailyDepositClaimedToday:
          map['dailyDepositClaimedToday'] as bool? ?? true,
      isProSubscribed: stillActive,
      proPlanId: map['proPlanId'] as String?,
      proExpiresAtMs: expiresMs,
      adsWatchedToday: (map['adsWatchedToday'] as num?)?.toInt() ?? 0,
      maxDailyAds:
          (map['maxDailyAds'] as num?)?.toInt() ??
          TokenCostPolicy.maxDailyRewardedAds,
      starterGranted: map['starterGranted'] as bool? ?? false,
      dailyCreditedToday: map['dailyCreditedToday'] as bool? ?? false,
    );
  }
}

class AdRewardGrantResult {
  const AdRewardGrantResult({
    required this.granted,
    required this.rewardTokens,
    required this.snapshot,
    this.reason,
  });

  final bool granted;
  final int rewardTokens;
  final WalletSnapshotData snapshot;
  final String? reason;
}

class PurchaseApplyResult {
  const PurchaseApplyResult({
    required this.applied,
    required this.duplicate,
    required this.snapshot,
  });

  final bool applied;
  final bool duplicate;
  final WalletSnapshotData snapshot;
}

/// Client interface to the server-enforced Cloud Firestore wallet & Cloud Functions.
abstract interface class WalletService {
  Future<WalletSnapshotData> syncWallet();

  Stream<WalletSnapshotData?> watchUserWallet(String uid);

  Future<AdRewardGrantResult> grantAdReward({required String rewardSessionId});

  Future<PurchaseApplyResult> verifyAndApplyPurchase({
    required String productId,
    required String purchaseToken,
  });
}

/// Production Firebase Cloud Functions + Cloud Firestore wallet client.
class FirebaseCloudWalletService implements WalletService {
  FirebaseCloudWalletService({this._functions, this._firestore});

  final FirebaseFunctions? _functions;
  final FirebaseFirestore? _firestore;

  FirebaseFunctions get _fn =>
      _functions ?? FirebaseFunctions.instanceFor(region: 'us-central1');

  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  @override
  Future<WalletSnapshotData> syncWallet() async {
    try {
      final callable = _fn.httpsCallable('syncUserWallet');
      final response = await callable.call<dynamic>(const <String, dynamic>{});
      final map = Map<String, dynamic>.from(response.data as Map);
      return WalletSnapshotData.fromMap(map);
    } on FirebaseFunctionsException catch (e) {
      throw StateError(e.message ?? 'Could not sync token wallet.');
    }
  }

  @override
  Stream<WalletSnapshotData?> watchUserWallet(String uid) {
    if (uid.trim().isEmpty) {
      return const Stream.empty();
    }
    return _db
        .collection('users')
        .doc(uid)
        .snapshots()
        .map((snap) {
          if (!snap.exists || snap.data() == null) return null;
          return WalletSnapshotData.fromMap(snap.data()!);
        })
        .handleError((Object _) {});
  }

  @override
  Future<AdRewardGrantResult> grantAdReward({
    required String rewardSessionId,
  }) async {
    try {
      final callable = _fn.httpsCallable('grantAdReward');
      final response = await callable.call<dynamic>({
        'rewardSessionId': rewardSessionId,
      });
      final map = Map<String, dynamic>.from(response.data as Map);
      final snapMap = Map<String, dynamic>.from(map['snapshot'] as Map);
      return AdRewardGrantResult(
        granted: map['granted'] == true,
        rewardTokens: (map['rewardTokens'] as num?)?.toInt() ?? 0,
        snapshot: WalletSnapshotData.fromMap(snapMap),
        reason: map['reason'] as String?,
      );
    } on FirebaseFunctionsException catch (e) {
      throw StateError(e.message ?? 'Could not grant ad reward.');
    }
  }

  @override
  Future<PurchaseApplyResult> verifyAndApplyPurchase({
    required String productId,
    required String purchaseToken,
  }) async {
    try {
      final callable = _fn.httpsCallable('verifyAndApplyPurchase');
      final response = await callable.call<dynamic>({
        'productId': productId,
        'purchaseToken': purchaseToken,
      });
      final map = Map<String, dynamic>.from(response.data as Map);
      final snapMap = Map<String, dynamic>.from(map['snapshot'] as Map);
      return PurchaseApplyResult(
        applied: map['applied'] == true,
        duplicate: map['duplicate'] == true,
        snapshot: WalletSnapshotData.fromMap(snapMap),
      );
    } on FirebaseFunctionsException catch (e) {
      throw StateError(e.message ?? 'Purchase verification failed.');
    }
  }
}
