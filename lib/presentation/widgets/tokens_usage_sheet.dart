import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/constants/token_cost_policy.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../blocs/credits/credits_bloc.dart';
import 'premium_sheet.dart';

/// Shared Tokens & Usage screen shown from Home AppBar Tokens pill, Settings,
/// and insufficient-token prompts before generating or regenerating captions.
class TokensUsageSheet extends StatelessWidget {
  const TokensUsageSheet({
    super.key,
    this.requiredTokens,
    this.videoDurationMs,
  });

  final int? requiredTokens;
  final int? videoDurationMs;

  static Future<void> show(
    BuildContext context, {
    int? requiredTokens,
    int? videoDurationMs,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bottomSheet,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => TokensUsageSheet(
        requiredTokens: requiredTokens,
        videoDurationMs: videoDurationMs,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        minChildSize: 0.55,
        maxChildSize: 0.94,
        builder: (context, scrollController) {
          return BlocBuilder<CreditsBloc, CreditsState>(
            builder: (context, state) {
              final needed = requiredTokens;
              final shortBy = needed != null && !state.isProActive
                  ? (needed - state.credits).clamp(0, 99999)
                  : 0;
              return Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
                child: Column(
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
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: AppColors.gold.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.toll_rounded,
                            color: AppColors.goldBright,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Tokens & Usage Guide',
                            style: AppTextStyles.sheetTitle,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.close,
                            color: AppColors.iconMuted,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    Expanded(
                      child: ListView(
                        controller: scrollController,
                        padding: const EdgeInsets.only(top: 6, bottom: 12),
                        children: [
                          if (state.statusMessage != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color:
                                    (state.statusIsError
                                            ? AppColors.red
                                            : AppColors.emerald)
                                        .withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color:
                                      (state.statusIsError
                                              ? AppColors.redBright
                                              : AppColors.emeraldBright)
                                          .withValues(alpha: 0.52),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    state.statusIsError
                                        ? Icons.error_outline_rounded
                                        : Icons.check_circle_outline_rounded,
                                    color: state.statusIsError
                                        ? AppColors.redBright
                                        : AppColors.emeraldBright,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Text(
                                      state.statusMessage!,
                                      style: AppTextStyles.bodyMedium.copyWith(
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (shortBy > 0 && videoDurationMs != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.red.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.redBright.withValues(
                                    alpha: 0.5,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.info_outline_rounded,
                                    color: AppColors.redBright,
                                    size: 19,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Need $needed tokens for ${TokenCostPolicy.bucketLabelForDurationMs(videoDurationMs!)} video ($shortBy more required).',
                                      style: AppTextStyles.bodyMedium.copyWith(
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  AppColors.gold.withValues(alpha: 0.18),
                                  AppColors.surface,
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppColors.gold.withValues(alpha: 0.48),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  state.isProActive
                                      ? 'Unlimited Pro Tokens'
                                      : '${state.credits} Tokens Remaining',
                                  style: AppTextStyles.heroTitle.copyWith(
                                    fontSize: 22,
                                    color: AppColors.goldBright,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  state.isProSubscribed
                                      ? 'Generate and regenerate captions on videos of any length without limits.'
                                      : '+${state.dailyDepositAmount} tokens added daily by default to your wallet.',
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: state.isProActive
                                      ? const [
                                          _InfoChip(
                                            icon: Icons.all_inclusive_rounded,
                                            label: 'Unlimited Generations',
                                          ),
                                          _InfoChip(
                                            icon: Icons.verified_rounded,
                                            label: 'Ad-Free Pro',
                                          ),
                                        ]
                                      : [
                                          _InfoChip(
                                            icon: Icons.autorenew_rounded,
                                            label:
                                                '+${state.dailyDepositAmount} Daily Free',
                                          ),
                                          const _InfoChip(
                                            icon: Icons
                                                .play_circle_outline_rounded,
                                            label:
                                                '+${TokenCostPolicy.watchAdRewardTokens} Per Ad',
                                          ),
                                          _InfoChip(
                                            icon: Icons.campaign_outlined,
                                            label:
                                                '${state.remainingAdsToday}/${state.maxDailyAds} Ads Left Today',
                                          ),
                                        ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Token Usage by Video Length',
                            style: AppTextStyles.sectionTitle,
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Tokens scale with video duration to match AI processing. Respective tokens are also used when regenerating captions.',
                            style: AppTextStyles.caption,
                          ),
                          const SizedBox(height: 10),
                          Container(
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.borderSubtle),
                            ),
                            child: Column(
                              children: [
                                for (
                                  var i = 0;
                                  i < TokenCostPolicy.tiers.length;
                                  i++
                                ) ...[
                                  if (i > 0)
                                    const Divider(
                                      height: 1,
                                      thickness: 0.6,
                                      color: AppColors.divider,
                                    ),
                                  _TierRow(tier: TokenCostPolicy.tiers[i]),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!state.isProActive) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            flex: 4,
                            child: OutlinedButton.icon(
                              onPressed:
                                  state.isWatchingAd ||
                                      state.remainingAdsToday <= 0
                                  ? null
                                  : () {
                                      context.read<CreditsBloc>().add(
                                        const ClaimBonusAdCreditsRequested(),
                                      );
                                    },
                              icon: state.isWatchingAd
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.goldBright,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.play_circle_outline_rounded,
                                      size: 16,
                                      color: AppColors.goldBright,
                                    ),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  state.remainingAdsToday <= 0
                                      ? 'Daily Ad Limit'
                                      : 'Watch Ad (+${TokenCostPolicy.watchAdRewardTokens})',
                                  maxLines: 1,
                                  softWrap: false,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.goldBright,
                                side: const BorderSide(color: AppColors.gold),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                minimumSize: const Size.fromHeight(48),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 5,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.of(context).pop();
                                PremiumSheet.show(context);
                              },
                              icon: const Icon(
                                Icons.workspace_premium_rounded,
                                size: 17,
                              ),
                              label: const FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'Buy Premium • Unlimited',
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.gold,
                                foregroundColor: AppColors.onAccent,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                minimumSize: const Size.fromHeight(48),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.emeraldBright),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _TierRow extends StatelessWidget {
  const _TierRow({required this.tier});

  final TokenPricingTier tier;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tier.label, style: AppTextStyles.rowTitle),
                const SizedBox(height: 2),
                Text(tier.subtitle, style: AppTextStyles.caption),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.gold.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.42)),
            ),
            child: Text(
              '${tier.tokens} Tokens',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.goldBright,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
