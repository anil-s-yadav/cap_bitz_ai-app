import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/constants/app_constants.dart';
import 'core/di/injection_container.dart';
import 'core/theme/app_theme.dart';
import 'presentation/blocs/credits/credits_bloc.dart';
import 'presentation/blocs/model_manager/model_manager_bloc.dart';
import 'presentation/blocs/navigation/navigation_cubit.dart';
import 'presentation/blocs/projects/projects_bloc.dart';
import 'presentation/blocs/settings/settings_bloc.dart';
import 'presentation/pages/main_shell_page.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureDependencies();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const CapBitzApp());
}

class CapBitzApp extends StatelessWidget {
  const CapBitzApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<NavigationCubit>.value(value: sl<NavigationCubit>()),
        BlocProvider<ModelManagerBloc>.value(value: sl<ModelManagerBloc>()),
        BlocProvider<ProjectsBloc>.value(value: sl<ProjectsBloc>()),
        BlocProvider<SettingsBloc>.value(value: sl<SettingsBloc>()),
        BlocProvider<CreditsBloc>.value(value: sl<CreditsBloc>()),
      ],
      child: MaterialApp(
        title: AppConstants.playStoreTitle,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        home: const MainShellPage(),
      ),
    );
  }
}
