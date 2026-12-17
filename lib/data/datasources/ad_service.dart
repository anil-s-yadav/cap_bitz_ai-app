import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../core/constants/app_constants.dart';

/// Result of attempting to present a Rewarded Video Ad to earn tokens.
class AdRewardOutcome {
  const AdRewardOutcome({
    required this.rewarded,
    this.rewardSessionId,
    this.message,
  });

  final bool rewarded;
  final String? rewardSessionId;
  final String? message;
}

/// Abstraction for Rewarded, Interstitial, and Banner ad lifecycle.
abstract interface class AdService {
  bool get isNativeBannerSupported;

  String get bannerAdUnitId;

  Future<void> initialize();

  Future<void> showLaunchAd({required bool isProActive});

  Future<AdRewardOutcome> showRewardedAd();

  Future<void> showExportInterstitialAd({required bool isProActive});

  void dispose();
}

/// Production Google AdMob integration using `google_mobile_ads` (Test IDs in
/// dev; swap to live AdMob IDs via AndroidManifest / Info.plist / `--dart-define`).
class GoogleAdMobService implements AdService {
  AppOpenAd? _appOpenAd;
  DateTime? _appOpenLoadedAt;
  RewardedAd? _rewardedAd;
  InterstitialAd? _interstitialAd;
  bool _initialized = false;
  bool _launchShownThisSession = false;
  DateTime? _lastFullScreenAdShownAt;

  static const Duration _fullScreenAdCooldown = Duration(seconds: 60);
  static const Duration _appOpenMaxCacheAge = Duration(hours: 4);

  bool get _isIos => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  @override
  bool get isNativeBannerSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  String get _appOpenAdUnitId =>
      _isIos ? AppConstants.admobAppOpenIos : AppConstants.admobAppOpenAndroid;

  String get _rewardedAdUnitId => _isIos
      ? AppConstants.admobRewardedIos
      : AppConstants.admobRewardedAndroid;

  String get _interstitialAdUnitId => _isIos
      ? AppConstants.admobInterstitialIos
      : AppConstants.admobInterstitialAndroid;

  @override
  String get bannerAdUnitId =>
      _isIos ? AppConstants.admobBannerIos : AppConstants.admobBannerAndroid;

  @override
  Future<void> initialize() async {
    if (_initialized || !isNativeBannerSupported) return;
    _initialized = true;
    try {
      await MobileAds.instance.initialize();
      _refreshUmpConsentIfNeeded();
      _preloadAppOpen();
      _preloadRewarded();
      _preloadInterstitial();
    } catch (e) {
      debugPrint('[CapBitzAds] AdMob init skipped: $e');
    }
  }

  void _refreshUmpConsentIfNeeded() {
    try {
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () {
          ConsentForm.loadAndShowConsentFormIfRequired((_) {});
        },
        (error) {
          debugPrint('[CapBitzAds] Consent check skipped: ${error.message}');
        },
      );
    } catch (_) {}
  }

  void _preloadAppOpen() {
    if (!isNativeBannerSupported || _appOpenAd != null) return;
    AppOpenAd.load(
      adUnitId: _appOpenAdUnitId,
      request: const AdRequest(),
      adLoadCallback: AppOpenAdLoadCallback(
        onAdLoaded: (ad) {
          _appOpenAd = ad;
          _appOpenLoadedAt = DateTime.now();
        },
        onAdFailedToLoad: (error) {
          debugPrint('[CapBitzAds] AppOpen preload failed: ${error.message}');
          _appOpenAd = null;
          _appOpenLoadedAt = null;
        },
      ),
    );
  }

  Future<AppOpenAd?> _loadAppOpenOnLaunch() async {
    final cached = _appOpenAd;
    final loadedAt = _appOpenLoadedAt;
    if (cached != null &&
        loadedAt != null &&
        DateTime.now().difference(loadedAt) < _appOpenMaxCacheAge) {
      _appOpenAd = null;
      _appOpenLoadedAt = null;
      return cached;
    }
    if (cached != null) {
      cached.dispose();
      _appOpenAd = null;
      _appOpenLoadedAt = null;
    }

    final completer = Completer<AppOpenAd?>();
    AppOpenAd.load(
      adUnitId: _appOpenAdUnitId,
      request: const AdRequest(),
      adLoadCallback: AppOpenAdLoadCallback(
        onAdLoaded: (ad) {
          if (!completer.isCompleted) completer.complete(ad);
        },
        onAdFailedToLoad: (error) {
          debugPrint(
            '[CapBitzAds] AppOpen launch load failed: ${error.message}',
          );
          if (!completer.isCompleted) completer.complete(null);
        },
      ),
    );
    return completer.future.timeout(
      const Duration(seconds: 3),
      onTimeout: () => null,
    );
  }

  @override
  Future<void> showLaunchAd({required bool isProActive}) async {
    if (isProActive || !isNativeBannerSupported || _launchShownThisSession) {
      return;
    }
    final lastShown = _lastFullScreenAdShownAt;
    if (lastShown != null &&
        DateTime.now().difference(lastShown) < _fullScreenAdCooldown) {
      return;
    }

    _launchShownThisSession = true;
    await initialize();

    final ad = await _loadAppOpenOnLaunch();
    if (ad == null) {
      _preloadAppOpen();
      return;
    }

    final completer = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (dismissed) {
        dismissed.dispose();
        _lastFullScreenAdShownAt = DateTime.now();
        _preloadAppOpen();
        if (!completer.isCompleted) completer.complete();
      },
      onAdFailedToShowFullScreenContent: (failed, _) {
        failed.dispose();
        _preloadAppOpen();
        if (!completer.isCompleted) completer.complete();
      },
    );

    try {
      await ad.show();
      await completer.future.timeout(
        const Duration(seconds: 35),
        onTimeout: () {},
      );
    } catch (_) {
      _preloadAppOpen();
    }
  }

  void _preloadRewarded() {
    if (!isNativeBannerSupported || _rewardedAd != null) return;
    RewardedAd.load(
      adUnitId: _rewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) => _rewardedAd = ad,
        onAdFailedToLoad: (error) {
          debugPrint('[CapBitzAds] Rewarded preload failed: ${error.message}');
          _rewardedAd = null;
        },
      ),
    );
  }

  void _preloadInterstitial() {
    if (!isNativeBannerSupported || _interstitialAd != null) return;
    InterstitialAd.load(
      adUnitId: _interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _interstitialAd = ad,
        onAdFailedToLoad: (error) {
          debugPrint(
            '[CapBitzAds] Interstitial preload failed: ${error.message}',
          );
          _interstitialAd = null;
        },
      ),
    );
  }

  Future<RewardedAd?> _loadRewardedOnDemand() async {
    if (_rewardedAd != null) {
      final ad = _rewardedAd;
      _rewardedAd = null;
      return ad;
    }

    final completer = Completer<RewardedAd?>();
    RewardedAd.load(
      adUnitId: _rewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          if (!completer.isCompleted) completer.complete(ad);
        },
        onAdFailedToLoad: (error) {
          debugPrint('[CapBitzAds] Rewarded load failed: ${error.message}');
          if (!completer.isCompleted) completer.complete(null);
        },
      ),
    );
    return completer.future.timeout(
      const Duration(seconds: 12),
      onTimeout: () => null,
    );
  }

  @override
  Future<AdRewardOutcome> showRewardedAd() async {
    if (!isNativeBannerSupported) {
      return const AdRewardOutcome(
        rewarded: false,
        message: 'Rewarded ads are only supported on Android & iOS devices.',
      );
    }
    await initialize();

    final ad = await _loadRewardedOnDemand();
    if (ad == null) {
      _preloadRewarded();
      return const AdRewardOutcome(
        rewarded: false,
        message:
            'Ad is loading or unavailable right now. Check connection and try again.',
      );
    }

    final completer = Completer<AdRewardOutcome>();
    var earned = false;
    final sessionId = 'rew_${DateTime.now().microsecondsSinceEpoch}';

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (dismissed) {
        dismissed.dispose();
        _preloadRewarded();
        if (!completer.isCompleted) {
          completer.complete(
            earned
                ? AdRewardOutcome(rewarded: true, rewardSessionId: sessionId)
                : const AdRewardOutcome(
                    rewarded: false,
                    message: 'Watch the full video ad to earn +5 tokens.',
                  ),
          );
        }
      },
      onAdFailedToShowFullScreenContent: (failed, error) {
        failed.dispose();
        _preloadRewarded();
        if (!completer.isCompleted) {
          completer.complete(
            AdRewardOutcome(
              rewarded: false,
              message: 'Could not display ad: ${error.message}',
            ),
          );
        }
      },
    );

    try {
      await ad.setImmersiveMode(true);
    } catch (_) {}

    try {
      await ad.show(
        onUserEarnedReward: (_, _) {
          earned = true;
        },
      );
      _lastFullScreenAdShownAt = DateTime.now();
    } catch (_) {}

    return completer.future;
  }

  @override
  Future<void> showExportInterstitialAd({required bool isProActive}) async {
    if (isProActive || !isNativeBannerSupported) return;
    await initialize();

    final lastShown = _lastFullScreenAdShownAt;
    if (lastShown != null &&
        DateTime.now().difference(lastShown) < _fullScreenAdCooldown) {
      return;
    }

    final ad = _interstitialAd;
    _interstitialAd = null;
    if (ad == null) {
      _preloadInterstitial();
      return;
    }

    final completer = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (dismissed) {
        dismissed.dispose();
        _lastFullScreenAdShownAt = DateTime.now();
        _preloadInterstitial();
        if (!completer.isCompleted) completer.complete();
      },
      onAdFailedToShowFullScreenContent: (failed, _) {
        failed.dispose();
        _preloadInterstitial();
        if (!completer.isCompleted) completer.complete();
      },
    );

    try {
      await ad.show();
      await completer.future.timeout(
        const Duration(seconds: 45),
        onTimeout: () {},
      );
    } catch (_) {
      _preloadInterstitial();
    }
  }

  @override
  void dispose() {
    _appOpenAd?.dispose();
    _appOpenAd = null;
    _rewardedAd?.dispose();
    _rewardedAd = null;
    _interstitialAd?.dispose();
    _interstitialAd = null;
  }
}
