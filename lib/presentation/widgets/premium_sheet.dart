import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../blocs/credits/credits_bloc.dart';

/// CapBitz Premium & 1-Month Free Pro AI Models offer bottom sheet.
class PremiumSheet extends StatelessWidget {
  const PremiumSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bottomSheet,
      builder: (_) => const PremiumSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: BlocBuilder<CreditsBloc, CreditsState>(
        builder: (context, state) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        gradient: AppColors.goldBadgeGradient,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.workspace_premium_rounded,
                        color: AppColors.onAccent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'CapBitz Pro & Paid Models',
                            style: AppTextStyles.sheetTitle,
                          ),
                          Text(
                            state.isProSubscribed
                                ? 'Pro Subscription Active'
                                : state.hasTrialAccess
                                ? '1-Month Free Trial • ${state.trialDaysRemaining} days left'
                                : 'Free Trial Ended • Unlock Pro Models',
                            style: AppTextStyles.caption.copyWith(
                              color: state.hasPaidModelAccess
                                  ? AppColors.emeraldBright
                                  : AppColors.redBright,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: AppColors.iconMuted),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const _PerkRow(
                  icon: Icons.auto_awesome_rounded,
                  title: 'First 1 Month Free — All Pro Models Included',
                  subtitle:
                      'Try Small Q5 & Studio Medium Q5 free for 30 days before buying.',
                ),
                const SizedBox(height: 10),
                const _PerkRow(
                  icon: Icons.toll_rounded,
                  title: 'Daily Credit Deposits + Bonus Top-Ups',
                  subtitle:
                      'Receive +10 tokens every day automatically or go unlimited with Pro.',
                ),
                const SizedBox(height: 10),
                const _PerkRow(
                  icon: Icons.block_rounded,
                  title: 'Ad-Free Studio & Priority 1080p Exports',
                  subtitle:
                      'Remove interstitial ads & unlock all premium caption presets.',
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          context.read<CreditsBloc>().add(
                            const ClaimBonusAdCreditsRequested(),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                '+5 bonus tokens added (Ad reward demo)',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(
                          Icons.play_circle_outline_rounded,
                          size: 18,
                          color: AppColors.goldBright,
                        ),
                        label: const Text('+5 Tokens'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.goldBright,
                          side: const BorderSide(color: AppColors.gold),
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: () {
                          context.read<CreditsBloc>().add(
                            const ActivateProPlanRequested(),
                          );
                          Navigator.of(context).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Google Play Billing will connect here soon — all features are unlocked for now!',
                              ),
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.gold,
                          foregroundColor: AppColors.onAccent,
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          state.isProSubscribed
                              ? 'Pro Plan Active'
                              : 'Get Pro • ₹149/mo',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => context.read<CreditsBloc>().add(
                    const ToggleTrialSimulationRequested(),
                  ),
                  child: Text(
                    state.hasTrialAccess
                        ? 'Preview Post-Trial (After 1 Month) State'
                        : 'Restore 30-Day Free Trial Preview',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PerkRow extends StatelessWidget {
  const _PerkRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.gold, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.rowTitle),
                const SizedBox(height: 2),
                Text(subtitle, style: AppTextStyles.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
