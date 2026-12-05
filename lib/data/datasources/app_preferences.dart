import 'package:shared_preferences/shared_preferences.dart';

/// Persists first-launch completion and user preferences across app restarts.
class AppPreferences {
  AppPreferences(this._prefs);

  final SharedPreferences _prefs;

  static const String _keyFirstLaunchDone = 'capbitz_first_launch_done';
  static const String _keyCountryCode = 'capbitz_country_code';
  static const String _keyLanguageCode = 'capbitz_default_language_code';
  static const String _keyActiveModelId = 'capbitz_active_model_id';
  static const String _keyCreditsBalance = 'capbitz_credits_balance';
  static const String _keyLastDailyDepositDate =
      'capbitz_last_daily_deposit_date';
  static const String _keyFirstInstallMs = 'capbitz_first_install_ms';
  static const String _keyIsProSubscribed = 'capbitz_is_pro_subscribed';

  static Future<AppPreferences> create() async {
    final prefs = await SharedPreferences.getInstance();
    return AppPreferences(prefs);
  }

  bool get hasCompletedFirstLaunch =>
      _prefs.getBool(_keyFirstLaunchDone) ?? false;

  Future<void> setCompletedFirstLaunch(bool completed) =>
      _prefs.setBool(_keyFirstLaunchDone, completed);

  String get countryCode => _prefs.getString(_keyCountryCode) ?? 'IN';

  Future<void> setCountryCode(String code) =>
      _prefs.setString(_keyCountryCode, code);

  String get defaultLanguageCode =>
      _prefs.getString(_keyLanguageCode) ?? 'auto';

  Future<void> setDefaultLanguageCode(String code) =>
      _prefs.setString(_keyLanguageCode, code);

  String? get activeModelId => _prefs.getString(_keyActiveModelId);

  Future<void> setActiveModelId(String? modelId) async {
    if (modelId == null) {
      await _prefs.remove(_keyActiveModelId);
    } else {
      await _prefs.setString(_keyActiveModelId, modelId);
    }
  }

  int? get creditsBalance => _prefs.getInt(_keyCreditsBalance);

  Future<void> setCreditsBalance(int value) =>
      _prefs.setInt(_keyCreditsBalance, value);

  String? get lastDailyDepositDate =>
      _prefs.getString(_keyLastDailyDepositDate);

  Future<void> setLastDailyDepositDate(String dateKey) =>
      _prefs.setString(_keyLastDailyDepositDate, dateKey);

  int? get firstInstallMs => _prefs.getInt(_keyFirstInstallMs);

  Future<void> setFirstInstallMs(int epochMs) =>
      _prefs.setInt(_keyFirstInstallMs, epochMs);

  bool get isProSubscribed => _prefs.getBool(_keyIsProSubscribed) ?? false;

  Future<void> setProSubscribed(bool subscribed) =>
      _prefs.setBool(_keyIsProSubscribed, subscribed);
}
