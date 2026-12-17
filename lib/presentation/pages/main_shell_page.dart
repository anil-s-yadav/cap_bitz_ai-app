import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/di/injection_container.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/datasources/ad_service.dart';
import '../../data/datasources/app_platform_service.dart';
import '../blocs/auth/auth_cubit.dart';
import '../blocs/credits/credits_bloc.dart';
import '../blocs/navigation/navigation_cubit.dart';
import 'first_launch_setup_page.dart';
import 'google_sign_in_page.dart';
import 'home_page.dart';
import 'model_manager_page.dart';
import 'projects_page.dart';
import 'settings_page.dart';

/// Root 3-tab shell (Home, Projects, Settings) with startup Google Play
/// In-App Update listener.
class MainShellPage extends StatefulWidget {
  const MainShellPage({super.key});

  @override
  State<MainShellPage> createState() => _MainShellPageState();
}

class _MainShellPageState extends State<MainShellPage> {
  static const List<Widget> _pages = [
    HomePage(),
    ProjectsPage(),
    SettingsPage(),
  ];

  bool _promptedRestart = false;
  bool _launchAdScheduled = false;
  bool _sawSetupOrAuthGate = false;

  @override
  void initState() {
    super.initState();
    final platform = sl<AppPlatformService>();
    platform.updateReadyToInstall.addListener(_onUpdateReadyChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _runStartupUpdateCheck();
    });
  }

  @override
  void dispose() {
    sl<AppPlatformService>().updateReadyToInstall.removeListener(
      _onUpdateReadyChanged,
    );
    super.dispose();
  }

  Future<void> _runStartupUpdateCheck() async {
    final platform = sl<AppPlatformService>();
    final check = await platform.checkSilentlyOnStartup();
    if (!mounted || check == null) return;
    if (check.hasUpdate && check.flexibleAllowed && !check.immediateAllowed) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: const Text(
            'A new CapBitz update is available on Play Store.',
          ),
          action: SnackBarAction(
            label: 'Update',
            textColor: AppColors.emeraldBright,
            onPressed: () => platform.startFlexibleUpdate(),
          ),
        ),
      );
    }
  }

  void _onUpdateReadyChanged() {
    if (!mounted || _promptedRestart) return;
    final platform = sl<AppPlatformService>();
    if (!platform.updateReadyToInstall.value) return;
    _promptedRestart = true;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 8),
        content: const Text('App update downloaded and ready to install.'),
        action: SnackBarAction(
          label: 'Restart',
          textColor: AppColors.emeraldBright,
          onPressed: () => platform.completeFlexibleUpdate(),
        ),
      ),
    );
  }

  Future<void> _maybeShowLaunchAd() async {
    if (!mounted || !sl.isRegistered<AdService>()) return;
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;
    final creditsState = context.read<CreditsBloc>().state;
    await sl<AdService>().showLaunchAd(isProActive: creditsState.isProActive);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthCubit, AuthGateState>(
      builder: (context, authState) {
        if (!authState.isAuthenticated) {
          _sawSetupOrAuthGate = true;
          return const GoogleSignInPage();
        }

        return BlocBuilder<NavigationCubit, NavigationState>(
          builder: (context, navState) {
            if (navState.showCountryLanguageGate) {
              _sawSetupOrAuthGate = true;
              return const FirstLaunchSetupPage();
            }

            if (navState.showOnboardingGate) {
              _sawSetupOrAuthGate = true;
              return PopScope(
                canPop: false,
                onPopInvokedWithResult: (didPop, _) {
                  if (!didPop) {
                    context.read<NavigationCubit>().showFirstLaunchOnboarding(
                      false,
                    );
                  }
                },
                child: const ModelManagerPage(isFirstLaunch: true),
              );
            }

            if (!_launchAdScheduled && !_sawSetupOrAuthGate) {
              _launchAdScheduled = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                unawaited(_maybeShowLaunchAd());
              });
            }

            return PopScope(
              canPop: navState.tabIndex == 0,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop && navState.tabIndex != 0) {
                  context.read<NavigationCubit>().selectTab(0);
                }
              },
              child: Scaffold(
                backgroundColor: AppColors.background,
                extendBody: true,
                body: IndexedStack(index: navState.tabIndex, children: _pages),
                bottomNavigationBar: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppColors.bottomNav.withValues(alpha: 0.34),
                            AppColors.bottomNav.withValues(alpha: 0.48),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                        border: Border(
                          top: BorderSide(
                            color: Colors.white.withValues(alpha: 0.16),
                            width: 0.9,
                          ),
                        ),
                      ),
                      child: SafeArea(
                        top: false,
                        child: SizedBox(
                          height: 62,
                          child: Row(
                            children: [
                              _NavTabItem(
                                icon: Icons.home_outlined,
                                activeIcon: Icons.home_rounded,
                                label: 'Home',
                                active: navState.tabIndex == 0,
                                onTap: () => context
                                    .read<NavigationCubit>()
                                    .selectTab(0),
                              ),
                              _NavTabItem(
                                icon: Icons.folder_outlined,
                                activeIcon: Icons.folder_rounded,
                                label: 'Projects',
                                active: navState.tabIndex == 1,
                                onTap: () => context
                                    .read<NavigationCubit>()
                                    .selectTab(1),
                              ),
                              _NavTabItem(
                                icon: Icons.person_outline_rounded,
                                activeIcon: Icons.person_rounded,
                                label: 'Settings',
                                active: navState.tabIndex == 2,
                                onTap: () => context
                                    .read<NavigationCubit>()
                                    .selectTab(2),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _NavTabItem extends StatelessWidget {
  const _NavTabItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.textPrimary : AppColors.textMuted;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(active ? activeIcon : icon, color: color, size: 22),
            const SizedBox(height: 3),
            Text(
              label,
              style: AppTextStyles.navLabel.copyWith(
                color: color,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
