import 'package:cap_bitz/core/constants/app_constants.dart';
import 'package:cap_bitz/core/di/injection_container.dart';
import 'package:cap_bitz/data/datasources/app_platform_service.dart';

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

Future<void> configureTestDependencies({double initialCacheMb = 11.30}) {
  return configureDependencies(
    modelRepositoryOverride: MockModelRepository(),
    projectRepositoryOverride: MockProjectRepository(),
    transcriptionRepositoryOverride: MockTranscriptionRepository(),
    exportRepositoryOverride: MockExportRepository(),
    platformServiceOverride: TestAppPlatformService(),
    skipNativeServices: true,
    initialCacheMbOverride: initialCacheMb,
  );
}
