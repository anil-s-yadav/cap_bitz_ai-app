import 'dart:async';

import 'package:cap_bitz/core/constants/app_constants.dart';
import 'package:cap_bitz/core/constants/token_cost_policy.dart';
import 'package:cap_bitz/core/di/injection_container.dart';
import 'package:cap_bitz/data/datasources/ad_service.dart';
import 'package:cap_bitz/data/datasources/app_platform_service.dart';
import 'package:cap_bitz/data/datasources/auth_service.dart';
import 'package:cap_bitz/data/datasources/billing_service.dart';
import 'package:cap_bitz/data/datasources/cloud_wallet_service.dart';

import '../mocks/mock_export_repository.dart';
import '../mocks/mock_model_repository.dart';
import '../mocks/mock_project_repository.dart';
import '../mocks/mock_transcription_repository.dart';

class TestAppPlatformService extends AppPlatformService {
  @override
  Future<AppVersionInfo> getAppInfo() async => const AppVersionInfo(
    packageName: AppConstants.androidPackageId,
    versionName: '1.0.0',
    versionCode: 1,
  );

  @override
  Future<AppUpdateCheckResult> checkForAppUpdate() async =>
      const AppUpdateCheckResult(availability: AppUpdateAvailability.upToDate);

  @override
  Future<AppUpdateCheckResult?> checkSilentlyOnStartup() async => null;

  @override
  Future<bool> openExternalUrl(String url) async => true;

  @override
  Future<bool> openPlayStoreListing() async => true;

  @override
  Future<bool> sendFeedbackEmail() async => true;
}

class FakeAuthService implements AuthService {
  FakeAuthService({AuthUserInfo? initialUser, this.failNextSignIn = false})
    : _user = initialUser;

  static const AuthUserInfo defaultUser = AuthUserInfo(
    uid: 'google_uid_test_1',
    email: 'creator@capbitz.app',
    displayName: 'CapBitz Creator',
  );

  AuthUserInfo? _user;
  bool failNextSignIn;
  final _controller = StreamController<AuthUserInfo?>.broadcast();

  @override
  AuthUserInfo? get currentUser => _user;

  @override
  Stream<AuthUserInfo?> get authStateChanges => _controller.stream;

  @override
  Future<AuthUserInfo?> initializeAndRestore() async => _user;

  @override
  Future<AuthUserInfo> signInWithGoogle() async {
    if (failNextSignIn) {
      failNextSignIn = false;
      throw StateError('Google sign-in was canceled.');
    }
    _user = defaultUser;
    _controller.add(_user);
    return defaultUser;
  }

  @override
  Future<void> signOut() async {
    _user = null;
    _controller.add(null);
  }
}

class FakeAdService implements AdService {
  FakeAdService({this.rewardNextAd = true});

  bool rewardNextAd;
  int launchAdsShown = 0;
  int rewardedAdsShown = 0;
  int exportInterstitialsShown = 0;

  @override
  bool get isNativeBannerSupported => false;

  @override
  String get bannerAdUnitId => AppConstants.admobBannerAndroid;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> showLaunchAd({required bool isProActive}) async {
    if (!isProActive) {
      launchAdsShown++;
    }
  }

  @override
  Future<AdRewardOutcome> showRewardedAd() async {
    rewardedAdsShown++;
    if (!rewardNextAd) {
      return const AdRewardOutcome(
        rewarded: false,
        message: 'Video ad closed before completion.',
      );
    }
    return AdRewardOutcome(
      rewarded: true,
      rewardSessionId: 'fake_ad_sess_$rewardedAdsShown',
    );
  }

  @override
  Future<void> showExportInterstitialAd({required bool isProActive}) async {
    if (!isProActive) {
      exportInterstitialsShown++;
    }
  }

  @override
  void dispose() {}
}

class FakeWalletService implements WalletService {
  FakeWalletService({
    this.credits = AppConstants.starterFreeTokens,
    this.isProSubscribed = false,
    this.proPlanId,
    this.adsWatchedToday = 0,
  });

  int credits;
  bool isProSubscribed;
  String? proPlanId;
  int adsWatchedToday;
  final Set<String> _processedTxns = {};
  final StreamController<WalletSnapshotData?> _walletController =
      StreamController<WalletSnapshotData?>.broadcast();

  WalletSnapshotData _snapshot() {
    return WalletSnapshotData(
      credits: credits,
      dailyDepositAmount: AppConstants.dailyCreditDeposit,
      dailyDepositClaimedToday: true,
      isProSubscribed: isProSubscribed,
      proPlanId: proPlanId,
      adsWatchedToday: adsWatchedToday,
      maxDailyAds: TokenCostPolicy.maxDailyRewardedAds,
    );
  }

  @override
  Future<WalletSnapshotData> syncWallet() async => _snapshot();

  @override
  Stream<WalletSnapshotData?> watchUserWallet(String uid) =>
      _walletController.stream;

  @override
  Future<AdRewardGrantResult> grantAdReward({
    required String rewardSessionId,
  }) async {
    if (adsWatchedToday >= TokenCostPolicy.maxDailyRewardedAds) {
      return AdRewardGrantResult(
        granted: false,
        rewardTokens: 0,
        snapshot: _snapshot(),
        reason: 'Daily rewarded ad limit reached.',
      );
    }
    if (!_processedTxns.add('ad_$rewardSessionId')) {
      return AdRewardGrantResult(
        granted: false,
        rewardTokens: 0,
        snapshot: _snapshot(),
        reason: 'Reward already claimed.',
      );
    }
    credits += TokenCostPolicy.watchAdRewardTokens;
    adsWatchedToday += 1;
    final snap = _snapshot();
    _walletController.add(snap);
    return AdRewardGrantResult(
      granted: true,
      rewardTokens: TokenCostPolicy.watchAdRewardTokens,
      snapshot: snap,
    );
  }

  @override
  Future<PurchaseApplyResult> verifyAndApplyPurchase({
    required String productId,
    required String purchaseToken,
  }) async {
    final key = '$productId:$purchaseToken';
    if (!_processedTxns.add(key)) {
      return PurchaseApplyResult(
        applied: false,
        duplicate: true,
        snapshot: _snapshot(),
      );
    }
    if (productId == AppConstants.iapTokens100Id) {
      credits += AppConstants.tokensPack100Amount;
    } else {
      isProSubscribed = true;
      proPlanId = productId;
    }
    final snap = _snapshot();
    _walletController.add(snap);
    return PurchaseApplyResult(applied: true, duplicate: false, snapshot: snap);
  }
}

class FakeBillingService implements BillingService {
  FakeBillingService({required this.walletService});

  final FakeWalletService walletService;
  final StreamController<BillingUpdateEvent> _controller =
      StreamController<BillingUpdateEvent>.broadcast();
  int _tokenCounter = 0;

  @override
  Stream<BillingUpdateEvent> get updates => _controller.stream;

  @override
  Future<void> initialize() async {}

  @override
  Future<List<BillingProductInfo>> loadProducts() async => const [
    BillingProductInfo(
      id: AppConstants.iapTokens100Id,
      title: '100 Tokens Pack',
      priceLabel: AppConstants.tokensPack100PriceInr,
      isSubscription: false,
      isStoreAvailable: true,
    ),
    BillingProductInfo(
      id: AppConstants.iapProMonthlyId,
      title: 'Monthly',
      priceLabel: '₹199',
      isSubscription: true,
      isStoreAvailable: true,
    ),
    BillingProductInfo(
      id: AppConstants.iapProYearlyId,
      title: 'Yearly',
      priceLabel: '₹1,199',
      isSubscription: true,
      isStoreAvailable: true,
    ),
  ];

  @override
  Future<void> buyProduct(String productId) async {
    _tokenCounter++;
    final applied = await walletService.verifyAndApplyPurchase(
      productId: productId,
      purchaseToken: 'fake_play_tok_$_tokenCounter',
    );
    _controller.add(
      BillingUpdateEvent(
        status: BillingUpdateStatus.purchased,
        productId: productId,
        walletSnapshot: applied.snapshot,
        message: productId == AppConstants.iapTokens100Id
            ? '+100 Tokens added to your wallet!'
            : 'CapBitz Pro activated!',
      ),
    );
  }

  @override
  Future<void> restorePurchases() async {
    final snap = await walletService.syncWallet();
    _controller.add(
      BillingUpdateEvent(
        status: BillingUpdateStatus.restored,
        productId: snap.proPlanId,
        walletSnapshot: snap,
        message: snap.isProSubscribed
            ? 'CapBitz Pro subscription restored!'
            : 'No active Play Store subscriptions found.',
      ),
    );
  }

  @override
  void dispose() {
    _controller.close();
  }
}

Future<void> configureTestDependencies({
  double initialCacheMb = 11.30,
  bool authenticated = true,
  bool failNextGoogleSignIn = false,
  FakeWalletService? walletService,
  FakeAdService? adService,
  FakeBillingService? billingService,
}) {
  final wallet = walletService ?? FakeWalletService();
  final ads = adService ?? FakeAdService();
  final billing = billingService ?? FakeBillingService(walletService: wallet);

  return configureDependencies(
    modelRepositoryOverride: MockModelRepository(),
    projectRepositoryOverride: MockProjectRepository(),
    transcriptionRepositoryOverride: MockTranscriptionRepository(),
    exportRepositoryOverride: MockExportRepository(),
    platformServiceOverride: TestAppPlatformService(),
    authServiceOverride: FakeAuthService(
      initialUser: authenticated ? FakeAuthService.defaultUser : null,
      failNextSignIn: failNextGoogleSignIn,
    ),
    walletServiceOverride: wallet,
    adServiceOverride: ads,
    billingServiceOverride: billing,
    skipNativeServices: true,
    initialCacheMbOverride: initialCacheMb,
  );
}
