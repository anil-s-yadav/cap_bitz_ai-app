/// Application constants, Play Billing SKUs, AdMob config & legal URLs for CapBitz.
abstract final class AppConstants {
  static const String appName = 'CapBitz';
  static const String playStoreTitle = 'CapBitz: Auto Captions';
  static const String tagline = 'Auto Captions by Bitz AI';
  static const int starterFreeTokens = 20;
  static const int dailyCreditDeposit = 10;

  // Google Play Billing Product IDs (match Play Console in-app products & subscriptions).
  static const String iapTokens100Id = 'capbitz_tokens_100';
  static const String iapProMonthlyId = 'capbitz_pro_monthly';
  static const String iapProYearlyId = 'capbitz_pro_yearly';
  static const int tokensPack100Amount = 100;
  static const String tokensPack100PriceInr = '₹99';
  static const String proMonthlyPriceInr = '₹199/mo';
  static const String proYearlyPriceInr = '₹1,199/yr';

  // Official Google AdMob Test Unit IDs by default (override via --dart-define for release).
  static const String admobAppOpenAndroid = String.fromEnvironment(
    'CAPBITZ_ADMOB_APP_OPEN_ANDROID',
    defaultValue: 'ca-app-pub-3940256099942544/9257395921',
  );
  static const String admobAppOpenIos = String.fromEnvironment(
    'CAPBITZ_ADMOB_APP_OPEN_IOS',
    defaultValue: 'ca-app-pub-3940256099942544/5575463023',
  );
  static const String admobRewardedAndroid = String.fromEnvironment(
    'CAPBITZ_ADMOB_REWARDED_ANDROID',
    defaultValue: 'ca-app-pub-3940256099942544/5224354917',
  );
  static const String admobRewardedIos = String.fromEnvironment(
    'CAPBITZ_ADMOB_REWARDED_IOS',
    defaultValue: 'ca-app-pub-3940256099942544/1712485313',
  );
  static const String admobInterstitialAndroid = String.fromEnvironment(
    'CAPBITZ_ADMOB_INTERSTITIAL_ANDROID',
    defaultValue: 'ca-app-pub-3940256099942544/1033173712',
  );
  static const String admobInterstitialIos = String.fromEnvironment(
    'CAPBITZ_ADMOB_INTERSTITIAL_IOS',
    defaultValue: 'ca-app-pub-3940256099942544/4411468910',
  );
  static const String admobBannerAndroid = String.fromEnvironment(
    'CAPBITZ_ADMOB_BANNER_ANDROID',
    defaultValue: 'ca-app-pub-3940256099942544/6300978111',
  );
  static const String admobBannerIos = String.fromEnvironment(
    'CAPBITZ_ADMOB_BANNER_IOS',
    defaultValue: 'ca-app-pub-3940256099942544/2934735716',
  );

  static const String androidPackageId = 'com.otterbitz.capbitz';
  static const String playStoreUrl =
      'https://play.google.com/store/apps/details?id=$androidPackageId';
  static const String privacyPolicyUrl = 'https://capbitz.app/privacy-policy';
  static const String termsConditionsUrl = 'https://capbitz.app/terms';
  static const String supportEmail = 'support@capbitz.app';
}
