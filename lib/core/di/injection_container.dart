import 'package:get_it/get_it.dart';

import '../../data/datasources/app_preferences.dart';
import '../../data/repositories/mock_export_repository.dart';
import '../../data/repositories/mock_model_repository.dart';
import '../../data/repositories/mock_project_repository.dart';
import '../../data/repositories/mock_transcription_repository.dart';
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

final GetIt sl = GetIt.instance;

/// Registers all repositories and BLoCs.
///
/// Swap the mock repository registrations with real Whisper/FFmpeg/Sqflite
/// implementations once UI review is finalized.
Future<void> configureDependencies() async {
  await sl.reset();

  final preferences = await AppPreferences.create();
  sl.registerSingleton<AppPreferences>(preferences);

  // Repositories
  sl.registerLazySingleton<ModelRepository>(() => MockModelRepository());
  sl.registerLazySingleton<ProjectRepository>(() => MockProjectRepository());
  sl.registerLazySingleton<TranscriptionRepository>(
    () => MockTranscriptionRepository(),
  );
  sl.registerLazySingleton<ExportRepository>(() => MockExportRepository());

  // App-scoped BLoCs / Cubits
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
    () => SettingsBloc(preferences: sl<AppPreferences>()),
  );
  sl.registerLazySingleton<CreditsBloc>(() => CreditsBloc());

  // Flow-scoped / Factory BLoCs
  sl.registerFactory<ImportConfigBloc>(() => ImportConfigBloc());
  sl.registerFactory<ProcessingBloc>(
    () => ProcessingBloc(
      transcriptionRepository: sl<TranscriptionRepository>(),
      projectRepository: sl<ProjectRepository>(),
    ),
  );
  sl.registerFactory<CaptionEditorBloc>(() => CaptionEditorBloc());
  sl.registerFactory<ExportBloc>(
    () => ExportBloc(repository: sl<ExportRepository>()),
  );
}
