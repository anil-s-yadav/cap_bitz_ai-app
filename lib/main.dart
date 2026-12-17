import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
// Phase 1 Security: Anonymous sign-in disabled to prevent quota/token bypass.
// import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/constants/app_constants.dart';
import 'core/di/injection_container.dart';
import 'core/theme/app_theme.dart';
import 'data/datasources/ad_service.dart';
import 'data/datasources/billing_service.dart';
import 'firebase_options.dart';
import 'presentation/blocs/auth/auth_cubit.dart';
import 'presentation/blocs/credits/credits_bloc.dart';
import 'presentation/blocs/model_manager/model_manager_bloc.dart';
import 'presentation/blocs/navigation/navigation_cubit.dart';
import 'presentation/blocs/projects/projects_bloc.dart';
import 'presentation/blocs/settings/settings_bloc.dart';
import 'presentation/pages/main_shell_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  try {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode
          ? const AppleDebugProvider()
          : const AppleDeviceCheckProvider(),
    );
  } catch (e) {
    debugPrint('[CapBitzFirebase] App Check activation skipped: $e');
  }
  /* Legacy anonymous sign-in disabled for security (forced Google Sign-In active):
  try {
    final auth = FirebaseAuth.instance;
    if (auth.currentUser == null) {
      await auth.signInAnonymously();
    }
  } catch (e) {
    debugPrint('[CapBitzFirebase] Anonymous auth init deferred: $e');
  }
  */
  await configureDependencies();
  if (sl.isRegistered<AdService>()) {
    unawaited(sl<AdService>().initialize());
  }
  if (sl.isRegistered<BillingService>()) {
    unawaited(sl<BillingService>().initialize());
  }
  runApp(const CapBitzApp());
}

class CapBitzApp extends StatelessWidget {
  const CapBitzApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthCubit>.value(value: sl<AuthCubit>()),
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
