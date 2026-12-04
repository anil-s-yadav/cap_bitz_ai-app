import 'package:get_it/get_it.dart';

import '../../data/datasources/app_preferences.dart';
import '../../data/datasources/device_storage_service.dart';
import '../../data/datasources/media_probe_service.dart';
import '../../data/datasources/noto_font_service.dart';
import '../../data/repositories/ffmpeg_export_repository.dart';
import '../../data/repositories/local_model_repository.dart';
import '../../data/repositories/local_transcription_repository.dart';
import '../../data/repositories/media_picker_service.dart';
import '../../data/repositories/mock_export_repository.dart';
import '../../data/repositories/mock_model_repository.dart';
import '../../data/repositories/mock_project_repository.dart';
import '../../data/repositories/mock_transcription_repository.dart';
import '../../data/repositories/sqflite_project_repository.dart';
import '../../domain/repositories/export_repository.dart';
import '../../domain/repositories/model_repository.dart';
import '../../domain/repositories/project_repository.dart';
import '../../domain/repositories/transcription_repository.dart';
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

/// Configures Clean Architecture dependencies.
/// Set [useMocks] to `true` in unit/widget tests to bypass native plugins and network I/O.
Future<void> configureDependencies({bool useMocks = false}) async {
  if (sl.isRegistered<AppPreferences>()) {
    await sl.reset();
  }

  final prefs = await AppPreferences.create();
  sl.registerSingleton<AppPreferences>(prefs);

  if (useMocks) {
    sl.registerLazySingleton<ModelRepository>(() => MockModelRepository());
    sl.registerLazySingleton<ProjectRepository>(() => MockProjectRepository());
    sl.registerLazySingleton<TranscriptionRepository>(
      () => MockTranscriptionRepository(),
    );
    sl.registerLazySingleton<ExportRepository>(() => MockExportRepository());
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

    sl.registerSingleton<ModelRepository>(localModelRepo);
    sl.registerSingleton<ProjectRepository>(sqfliteProjectRepo);
    sl.registerLazySingleton<TranscriptionRepository>(
      () => LocalTranscriptionRepository(
        modelRepository: localModelRepo,
        storageService: storageService,
        mediaProbeService: probeService,
      ),
    );
    sl.registerLazySingleton<ExportRepository>(
      () => FfmpegExportRepository(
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
      storageService: useMocks ? null : sl<DeviceStorageService>(),
    ),
  );
  sl.registerLazySingleton<CreditsBloc>(() => CreditsBloc());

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
