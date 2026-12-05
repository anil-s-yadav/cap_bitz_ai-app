import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../blocs/credits/credits_bloc.dart';

/// Compact gold-rimmed pill showing current token balance (taps open Premium/top-up).
class TokensPill extends StatelessWidget {
  const TokensPill({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CreditsBloc, CreditsState>(
      builder: (context, state) {
        if (state.isProActive) {
          return const SizedBox.shrink();
        }
        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.gold.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.gold.withValues(alpha: 0.48),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.toll_rounded,
                    size: 13.5,
                    color: AppColors.goldBright,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    state.isProSubscribed ? 'PRO' : '${state.credits}',
                    style: AppTextStyles.tabularTimestamp.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.goldBright,
                    ),
                  ),
                  if (!state.isProSubscribed) ...[
                    const SizedBox(width: 3),
                    Text(
                      'Tokens',
                      style: AppTextStyles.caption.copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Right-aligned top bar cluster with Notification bell and Premium button.
class TopBarRightActions extends StatelessWidget {
  const TopBarRightActions({
    super.key,
    required this.onNotificationsTap,
    required this.onPremiumTap,
  });

  final VoidCallback onNotificationsTap;
  final VoidCallback onPremiumTap;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CreditsBloc, CreditsState>(
      builder: (context, state) {
        final unread = state.unreadCount;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: onNotificationsTap,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.surfacePill,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.border),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Icon(
                      Icons.notifications_none_rounded,
                      size: 19,
                      color: AppColors.textPrimary,
                    ),
                    if (unread > 0)
                      Positioned(
                        top: 7,
                        right: 7,
                        child: Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: AppColors.redBright,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: onPremiumTap,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  gradient: state.isProActive
                      ? AppColors.emeraldCtaGradient
                      : AppColors.goldBadgeGradient,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.workspace_premium_rounded,
                      size: 15,
                      color: AppColors.onAccent,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      state.isProSubscribed
                          ? 'PRO'
                          : state.hasTrialAccess
                          ? 'PRO • ${state.trialDaysRemaining}D'
                          : 'Premium',
                      style: AppTextStyles.caption.copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.onAccent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
