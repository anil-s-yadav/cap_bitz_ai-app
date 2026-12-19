import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_constants.dart';

enum AppUpdateAvailability { upToDate, available, downloaded, unavailable }

class AppVersionInfo {
  const AppVersionInfo({
    required this.packageName,
    required this.versionName,
    required this.versionCode,
  });

  final String packageName;
  final String versionName;
  final int versionCode;

  String get displayVersion => 'v$versionName';
}

class AppUpdateCheckResult {
  const AppUpdateCheckResult({
    required this.availability,
    this.immediateAllowed = false,
    this.flexibleAllowed = false,
    this.availableVersionCode,
    this.clientVersionStalenessDays,
    this.updatePriority = 0,
    this.errorMessage,
  });

  final AppUpdateAvailability availability;
  final bool immediateAllowed;
  final bool flexibleAllowed;
  final int? availableVersionCode;
  final int? clientVersionStalenessDays;
  final int updatePriority;
  final String? errorMessage;

  bool get hasUpdate => availability == AppUpdateAvailability.available;
  bool get isDownloaded => availability == AppUpdateAvailability.downloaded;
}

/// Platform channel bridge for Google Play In-App Updates, app version info,
/// and external browser / Play Store / feedback intents.
class AppPlatformService {
  AppPlatformService() {
    _channel.setMethodCallHandler(_handleNativeCallback);
  }

  static const MethodChannel _channel = MethodChannel(
    'com.otterbitz.capbitz/app_services',
  );

  // Google Play AppUpdateInfo constants (com.google.android.play.core.install.model).
  static const int _updateAvailable = 2;
  static const int _updateInProgress = 3;
  static const int _installStatusDownloaded = 11;

  /// Notifies UI listeners when a flexible Play update finishes downloading in
  /// the background and is ready to restart & install.
  final ValueNotifier<bool> updateReadyToInstall = ValueNotifier<bool>(false);

  AppVersionInfo _cachedVersion = const AppVersionInfo(
    packageName: AppConstants.androidPackageId,
    versionName: '1.0.0',
    versionCode: 1,
  );
  bool _startupChecked = false;

  AppVersionInfo get cachedVersion => _cachedVersion;

  Future<dynamic> _handleNativeCallback(MethodCall call) async {
    if (call.method == 'onUpdateInstallState' && call.arguments is Map) {
      final args = call.arguments as Map;
      final status = (args['installStatus'] as num?)?.toInt();
      if (status == _installStatusDownloaded) {
        updateReadyToInstall.value = true;
      }
    }
    return null;
  }

  Future<AppVersionInfo> getAppInfo() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('getAppInfo');
      if (raw != null) {
        _cachedVersion = AppVersionInfo(
          packageName:
              (raw['packageName'] as String?) ?? AppConstants.androidPackageId,
          versionName: (raw['versionName'] as String?) ?? '1.0.0',
          versionCode: (raw['versionCode'] as num?)?.toInt() ?? 1,
        );
      }
    } on MissingPluginException {
      // Headless / test environment keeps fallback version metadata.
    } on PlatformException {
      // Ignore transient query errors.
    }
    return _cachedVersion;
  }

  Future<AppUpdateCheckResult> checkForAppUpdate() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'checkForAppUpdate',
      );
      if (raw == null || raw['status'] != 'ok') {
        return AppUpdateCheckResult(
          availability: AppUpdateAvailability.unavailable,
          errorMessage: raw?['error'] as String?,
        );
      }

      final installStatus = (raw['installStatus'] as num?)?.toInt() ?? 0;
      if (installStatus == _installStatusDownloaded) {
        updateReadyToInstall.value = true;
        return AppUpdateCheckResult(
          availability: AppUpdateAvailability.downloaded,
          availableVersionCode: (raw['availableVersionCode'] as num?)?.toInt(),
        );
      }

      final availabilityCode =
          (raw['updateAvailability'] as num?)?.toInt() ?? 0;
      if (availabilityCode == _updateAvailable ||
          availabilityCode == _updateInProgress) {
        return AppUpdateCheckResult(
          availability: AppUpdateAvailability.available,
          immediateAllowed: (raw['immediateAllowed'] as bool?) ?? false,
          flexibleAllowed: (raw['flexibleAllowed'] as bool?) ?? false,
          availableVersionCode: (raw['availableVersionCode'] as num?)?.toInt(),
          clientVersionStalenessDays:
              (raw['clientVersionStalenessDays'] as num?)?.toInt(),
          updatePriority: (raw['updatePriority'] as num?)?.toInt() ?? 0,
        );
      }

      return const AppUpdateCheckResult(
        availability: AppUpdateAvailability.upToDate,
      );
    } on MissingPluginException {
      return const AppUpdateCheckResult(
        availability: AppUpdateAvailability.unavailable,
      );
    } on PlatformException catch (e) {
      return AppUpdateCheckResult(
        availability: AppUpdateAvailability.unavailable,
        errorMessage: e.message,
      );
    }
  }

  /// Runs once after app startup to check Google Play for updates without
  /// disrupting headless tests or non-Play builds.
  Future<AppUpdateCheckResult?> checkSilentlyOnStartup() async {
    if (_startupChecked) return null;
    _startupChecked = true;
    await getAppInfo();
    final check = await checkForAppUpdate();
    if (check.isDownloaded) {
      updateReadyToInstall.value = true;
      return check;
    }
    if (check.hasUpdate &&
        check.immediateAllowed &&
        (check.updatePriority >= 4 ||
            (check.clientVersionStalenessDays ?? 0) >= 7)) {
      await startImmediateUpdate();
    }
    return check;
  }

  Future<String> startFlexibleUpdate() async {
    try {
      final res = await _channel.invokeMethod<String>('startFlexibleUpdate');
      if (res == 'downloaded') {
        updateReadyToInstall.value = true;
      }
      return res ?? 'cancelled';
    } on MissingPluginException {
      return 'unavailable';
    } on PlatformException {
      return 'failed';
    }
  }

  Future<String> startImmediateUpdate() async {
    try {
      final res = await _channel.invokeMethod<String>('startImmediateUpdate');
      return res ?? 'cancelled';
    } on MissingPluginException {
      return 'unavailable';
    } on PlatformException {
      return 'failed';
    }
  }

  Future<bool> completeFlexibleUpdate() async {
    try {
      final ok = await _channel.invokeMethod<bool>('completeFlexibleUpdate');
      if (ok == true) {
        updateReadyToInstall.value = false;
      }
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> openExternalUrl(String url) async {
    try {
      final opened = await _channel.invokeMethod<bool>('openExternalUrl', {
        'url': url,
      });
      return opened ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> openPlayStoreListing() async {
    try {
      final opened = await _channel.invokeMethod<bool>('openPlayStoreListing');
      return opened ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> sendFeedbackEmail() {
    final subject = Uri.encodeComponent(
      '${AppConstants.playStoreTitle} Feedback (${_cachedVersion.displayVersion})',
    );
    return openExternalUrl(
      'mailto:${AppConstants.supportEmail}?subject=$subject',
    );
  }

  void dispose() {
    updateReadyToInstall.dispose();
  }
}
