import 'dart:async';

import 'package:cap_bitz/core/constants/app_constants.dart';
import 'package:cap_bitz/core/di/injection_container.dart';
import 'package:cap_bitz/data/datasources/app_platform_service.dart';
import 'package:cap_bitz/data/datasources/auth_service.dart';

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

Future<void> configureTestDependencies({
  double initialCacheMb = 11.30,
  bool authenticated = true,
  bool failNextGoogleSignIn = false,
}) {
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
    skipNativeServices: true,
    initialCacheMbOverride: initialCacheMb,
  );
}
