import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../blocs/navigation/navigation_cubit.dart';
import 'first_launch_setup_page.dart';
import 'home_page.dart';
import 'model_manager_page.dart';
import 'projects_page.dart';
import 'settings_page.dart';

/// Root 3-tab shell matching Screenshots 1 & 5 (Home, Projects, Settings).
class MainShellPage extends StatelessWidget {
  const MainShellPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<NavigationCubit, NavigationState>(
      builder: (context, navState) {
        if (navState.showCountryLanguageGate) {
          return const FirstLaunchSetupPage();
        }

        if (navState.showOnboardingGate) {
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

        const pages = [HomePage(), ProjectsPage(), SettingsPage()];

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
            body: IndexedStack(index: navState.tabIndex, children: pages),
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
                            onTap: () =>
                                context.read<NavigationCubit>().selectTab(0),
                          ),
                          _NavTabItem(
                            icon: Icons.folder_outlined,
                            activeIcon: Icons.folder_rounded,
                            label: 'Projects',
                            active: navState.tabIndex == 1,
                            onTap: () =>
                                context.read<NavigationCubit>().selectTab(1),
                          ),
                          _NavTabItem(
                            icon: Icons.person_outline_rounded,
                            activeIcon: Icons.person_rounded,
                            label: 'Settings',
                            active: navState.tabIndex == 2,
                            onTap: () =>
                                context.read<NavigationCubit>().selectTab(2),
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
