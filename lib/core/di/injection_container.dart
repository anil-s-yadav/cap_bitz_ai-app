import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';

import '../../data/datasources/ad_service.dart';
import '../../data/datasources/app_platform_service.dart';
import '../../data/datasources/app_preferences.dart';
import '../../data/datasources/auth_service.dart';
import '../../data/datasources/billing_service.dart';
import '../../data/datasources/cloud_wallet_service.dart';
import '../../data/datasources/device_storage_service.dart';
import '../../data/datasources/media_probe_service.dart';
import '../../data/datasources/noto_font_service.dart';
import '../../data/repositories/cloud_transcription_repository.dart';
import '../../data/repositories/ffmpeg_export_repository.dart';
import '../../data/repositories/local_model_repository.dart';
// Phase 1 Cloud ASR active; keep local whisper repo import ready if needed:
// import '../../data/repositories/local_transcription_repository.dart';
import '../../data/repositories/media_picker_service.dart';
import '../../data/repositories/sqflite_project_repository.dart';
import '../../domain/repositories/export_repository.dart';
import '../../domain/repositories/model_repository.dart';
import '../../domain/repositories/project_repository.dart';
import '../../domain/repositories/transcription_repository.dart';
import '../../presentation/blocs/auth/auth_cubit.dart';
import '../../presentation/blocs/caption_editor/caption_editor_bloc.dart';
import '../../presentation/blocs/credits/credits_bloc.dart';
import '../../presentation/blocs/export/export_bloc.dart';
import '../../presentation/blocs/import_config/import_config_bloc.dart';
import '../../presentation/blocs/model_manager/model_manager_bloc.dart';
import '../../presentation/blocs/navigation/navigation_cubit.dart';
import '../../presentation/blocs/processing/processing_bloc.dart';
import '../../presentation/blocs/projects/projects_bloc.dart';
import '../../presentation/blocs/settings/settings_bloc.dart';

final sl = GetIt.instance;

/// Configures production Clean Architecture dependencies.
/// Optional override parameters allow isolated unit/widget testing without
/// bundling mock implementations in `lib/`.
Future<void> configureDependencies({
  ModelRepository? modelRepositoryOverride,
  ProjectRepository? projectRepositoryOverride,
  TranscriptionRepository? transcriptionRepositoryOverride,
  ExportRepository? exportRepositoryOverride,
  AppPlatformService? platformServiceOverride,
  AuthService? authServiceOverride,
  WalletService? walletServiceOverride,
  AdService? adServiceOverride,
  BillingService? billingServiceOverride,
  bool skipNativeServices = false,
  double initialCacheMbOverride = 0.0,
}) async {
  if (sl.isRegistered<AppPreferences>()) {
    await sl.reset();
  }

  final prefs = await AppPreferences.create();
  sl.registerSingleton<AppPreferences>(prefs);

  final platformService = platformServiceOverride ?? AppPlatformService();
  sl.registerSingleton<AppPlatformService>(platformService);

  final authService = authServiceOverride ?? FirebaseAuthService();
  if (!skipNativeServices) {
    try {
      await authService.initializeAndRestore();
    } catch (e) {
      debugPrint('[CapBitzAuth] Auth restore deferred: $e');
    }
  }
  sl.registerSingleton<AuthService>(authService);

  final walletService =
      walletServiceOverride ??
      (skipNativeServices ? null : FirebaseCloudWalletService());
  if (walletService != null) {
    sl.registerSingleton<WalletService>(walletService);
  }

  final adService =
      adServiceOverride ?? (skipNativeServices ? null : GoogleAdMobService());
  if (adService != null) {
    sl.registerSingleton<AdService>(adService, dispose: (s) => s.dispose());
  }

  final billingService =
      billingServiceOverride ??
      (!skipNativeServices && walletService != null
          ? PlayBillingService(walletService: walletService)
          : null);
  if (billingService != null) {
    sl.registerSingleton<BillingService>(
      billingService,
      dispose: (s) => s.dispose(),
    );
  }

  if (skipNativeServices) {
    sl.registerLazySingleton<ModelRepository>(() => modelRepositoryOverride!);
    sl.registerLazySingleton<ProjectRepository>(
      () => projectRepositoryOverride!,
    );
    sl.registerLazySingleton<TranscriptionRepository>(
      () => transcriptionRepositoryOverride!,
    );
    sl.registerLazySingleton<ExportRepository>(() => exportRepositoryOverride!);
  } else {
    final storageService = DeviceStorageService();
    final fontService = NotoFontService();
    final probeService = MediaProbeService(storageService);
    final localModelRepo = LocalModelRepository(
      prefs: prefs,
      storageService: storageService,
    );
    final sqfliteProjectRepo = SqfliteProjectRepository(
      mediaProbeService: probeService,
    );

    sl.registerSingleton<DeviceStorageService>(storageService);
    sl.registerSingleton<NotoFontService>(fontService);
    sl.registerSingleton<MediaProbeService>(probeService);
    sl.registerSingleton<LocalModelRepository>(localModelRepo);
    sl.registerSingleton<SqfliteProjectRepository>(sqfliteProjectRepo);

    sl.registerSingleton<ModelRepository>(
      modelRepositoryOverride ?? localModelRepo,
    );
    sl.registerSingleton<ProjectRepository>(
      projectRepositoryOverride ?? sqfliteProjectRepo,
    );
    sl.registerLazySingleton<TranscriptionRepository>(
      () =>
          transcriptionRepositoryOverride ??
          CloudTranscriptionRepository(
            storageService: storageService,
            mediaProbeService: probeService,
          ),
      // Phase 1 Cloud ASR active (keeps local GGML repo preserved for fallback):
      // LocalTranscriptionRepository(
      //   modelRepository: localModelRepo,
      //   storageService: storageService,
      //   mediaProbeService: probeService,
      // ),
    );
    sl.registerLazySingleton<ExportRepository>(
      () =>
          exportRepositoryOverride ??
          FfmpegExportRepository(
            fontService: fontService,
            storageService: storageService,
            mediaProbeService: probeService,
          ),
    );
    sl.registerLazySingleton<MediaPickerService>(
      () =>
          MediaPickerService(onImportFile: sqfliteProjectRepo.importLocalVideo),
    );
  }

  sl.registerLazySingleton<AuthCubit>(
    () => AuthCubit(authService: sl<AuthService>()),
  );
  sl.registerLazySingleton<NavigationCubit>(
    () => NavigationCubit(preferences: sl<AppPreferences>()),
  );
  sl.registerLazySingleton<ModelManagerBloc>(
    () =>
        ModelManagerBloc(repository: sl<ModelRepository>())
          ..add(const LoadModelsRequested()),
  );
  sl.registerLazySingleton<ProjectsBloc>(
    () =>
        ProjectsBloc(repository: sl<ProjectRepository>())
          ..add(const LoadProjectsRequested()),
  );
  sl.registerLazySingleton<SettingsBloc>(
    () => SettingsBloc(
      preferences: sl<AppPreferences>(),
      storageService: skipNativeServices ? null : sl<DeviceStorageService>(),
      initialCacheMb: initialCacheMbOverride,
    ),
  );
  sl.registerLazySingleton<CreditsBloc>(
    () => CreditsBloc(
      preferences: sl<AppPreferences>(),
      walletService: sl.isRegistered<WalletService>()
          ? sl<WalletService>()
          : null,
      adService: sl.isRegistered<AdService>() ? sl<AdService>() : null,
      billingService: sl.isRegistered<BillingService>()
          ? sl<BillingService>()
          : null,
      authService: sl<AuthService>(),
    ),
  );

  sl.registerFactory<ImportConfigBloc>(() => ImportConfigBloc());
  sl.registerFactory<ProcessingBloc>(
    () => ProcessingBloc(
      transcriptionRepository: sl<TranscriptionRepository>(),
      projectRepository: sl<ProjectRepository>(),
    ),
  );
  sl.registerFactory<CaptionEditorBloc>(
    () => CaptionEditorBloc(projectRepository: sl<ProjectRepository>()),
  );
  sl.registerFactory<ExportBloc>(
    () => ExportBloc(repository: sl<ExportRepository>()),
  );
}
