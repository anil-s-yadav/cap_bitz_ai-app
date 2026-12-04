import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/caption_style_config.dart';
import '../../domain/entities/whisper_language.dart';

/// Persists first-launch completion and user preferences across app restarts.
class AppPreferences {
  AppPreferences(this._prefs);

  final SharedPreferences _prefs;

  static const String _keyFirstLaunchDone = 'capbitz_first_launch_done';
  static const String _keyCountryCode = 'capbitz_country_code';
  static const String _keyLanguageCode = 'capbitz_default_language_code';
  static const String _keyDensity = 'capbitz_default_density';
  static const String _keyResolution = 'capbitz_default_resolution';
  static const String _keyActiveModelId = 'capbitz_active_model_id';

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

  CaptionDensity get defaultDensity {
    final saved = _prefs.getString(_keyDensity);
    return CaptionDensity.values.firstWhere(
      (d) => d.name == saved,
      orElse: () => CaptionDensity.shortFormReels,
    );
  }

  Future<void> setDefaultDensity(CaptionDensity density) =>
      _prefs.setString(_keyDensity, density.name);

  ExportResolution get defaultResolution {
    final saved = _prefs.getString(_keyResolution);
    return ExportResolution.values.firstWhere(
      (r) => r.name == saved,
      orElse: () => ExportResolution.p1080,
    );
  }

  Future<void> setDefaultResolution(ExportResolution resolution) =>
      _prefs.setString(_keyResolution, resolution.name);

  String? get activeModelId => _prefs.getString(_keyActiveModelId);

  Future<void> setActiveModelId(String? modelId) async {
    if (modelId == null) {
      await _prefs.remove(_keyActiveModelId);
    } else {
      await _prefs.setString(_keyActiveModelId, modelId);
    }
  }
}
