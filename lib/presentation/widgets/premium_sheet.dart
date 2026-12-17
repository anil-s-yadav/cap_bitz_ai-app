import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/token_cost_policy.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../blocs/credits/credits_bloc.dart';

/// Full-screen CapBitz Pro, Token Pack & Play Billing screen.
class PremiumSheet extends StatefulWidget {
  const PremiumSheet({super.key});

  static Future<void> show(BuildContext context) {
    return Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => const PremiumSheet(),
      ),
    );
  }

  @override
  State<PremiumSheet> createState() => _PremiumSheetState();
}

class _PremiumSheetState extends State<PremiumSheet> {
  bool _yearlySelected = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Positioned(
            top: -120,
            left: 0,
            right: 0,
            child: RepaintBoundary(
              child: IgnorePointer(
                child: Container(
                  height: 360,
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.25),
                      radius: 0.95,
                      colors: [
                        AppColors.gold.withValues(alpha: 0.20),
                        const Color(0xFF282C3C).withValues(alpha: 0.22),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.52, 1.0],
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: BlocBuilder<CreditsBloc, CreditsState>(
              builder: (context, state) {
                final planPriceLabel = _yearlySelected
                    ? AppConstants.proYearlyPriceInr
                    : AppConstants.proMonthlyPriceInr;
                final selectedProductId = _yearlySelected
                    ? AppConstants.iapProYearlyId
                    : AppConstants.iapProMonthlyId;
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 12, 4),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              gradient: AppColors.goldBadgeGradient,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.workspace_premium_rounded,
                                  size: 14,
                                  color: AppColors.onAccent,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'CAPBITZ PRO',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.onAccent,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            icon: const Icon(
                              Icons.close,
                              color: AppColors.textPrimary,
                            ),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                        children: [
                          const Text(
                            'CapBitz Pro & Token Packs',
                            style: AppTextStyles.heroTitle,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            state.isProSubscribed
                                ? 'Pro Subscription Active • Ad-Free Unlimited Studio'
                                : 'Go ad-free with unlimited Bitz AI captions or top up tokens',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: state.isProActive
                                  ? AppColors.emeraldBright
                                  : AppColors.goldBright,
                            ),
                          ),
                          if (state.statusMessage != null) ...[
                            const SizedBox(height: 10),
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
                          ],
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppColors.gold.withValues(alpha: 0.36),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: AppColors.gold.withValues(
                                      alpha: 0.16,
                                    ),
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: const Icon(
                                    Icons.toll_rounded,
                                    color: AppColors.goldBright,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        state.isProActive
                                            ? 'Unlimited Pro Tokens'
                                            : '${state.credits} Tokens Available',
                                        style: AppTextStyles.rowTitle.copyWith(
                                          color: AppColors.goldBright,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        state.isProActive
                                            ? 'Ad-free HD exports & unlimited Bitz AI captions'
                                            : '+${state.dailyDepositAmount} free tokens/day • Watch ads (+${TokenCostPolicy.watchAdRewardTokens}) up to ${state.maxDailyAds}x/day',
                                        style: AppTextStyles.caption,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (!state.isProActive) ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _PlanTile(
                                    title: 'Monthly',
                                    price: '₹199',
                                    originalPrice: '₹399',
                                    discountBadge: '50% OFF',
                                    period: 'per month',
                                    selected: !_yearlySelected,
                                    onTap: () =>
                                        setState(() => _yearlySelected = false),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _PlanTile(
                                    title: 'Yearly',
                                    price: '₹1,199',
                                    originalPrice: '₹2,399',
                                    discountBadge: '50% OFF',
                                    period: 'per year • ₹100/mo',
                                    secondaryBadge: 'BEST VALUE',
                                    selected: _yearlySelected,
                                    onTap: () =>
                                        setState(() => _yearlySelected = true),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.emerald.withValues(
                                    alpha: 0.45,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: AppColors.emerald.withValues(
                                        alpha: 0.16,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.bolt_rounded,
                                      color: AppColors.emeraldBright,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  const Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '100 Tokens Pack',
                                          style: AppTextStyles.rowTitle,
                                        ),
                                        SizedBox(height: 2),
                                        Text(
                                          'Pay as you go • Tokens never expire',
                                          style: AppTextStyles.caption,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    onPressed: state.isPurchasing
                                        ? null
                                        : () {
                                            context.read<CreditsBloc>().add(
                                              const PurchaseProductRequested(
                                                AppConstants.iapTokens100Id,
                                              ),
                                            );
                                          },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.emerald,
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    child: const Text(
                                      'Buy ₹99',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                          ],
                          _PlanComparisonCard(
                            title: state.isProSubscribed
                                ? 'Current Plan • CapBitz Pro'
                                : 'CapBitz Pro • Everything in Free + More',
                            badge: state.isProActive ? 'ACTIVE' : 'PRO',
                            isPro: true,
                            items: const [
                              _PlanFeatureItem(
                                icon: Icons.block_rounded,
                                text:
                                    '100% Ad-free studio (no banners, no export ads)',
                              ),
                              _PlanFeatureItem(
                                icon: Icons.all_inclusive_rounded,
                                text:
                                    'Unlimited Bitz AI captions & regenerations',
                              ),
                              _PlanFeatureItem(
                                icon: Icons.hd_rounded,
                                text: '1080p HD Studio-Level export',
                              ),
                              _PlanFeatureItem(
                                icon: Icons.bolt_rounded,
                                text: 'Unlimited exports',
                              ),
                              _PlanFeatureItem(
                                icon: Icons.style_rounded,
                                text: 'All creator caption templates included',
                              ),
                            ],
                          ),
                          if (!state.isProActive) ...[
                            const SizedBox(height: 14),
                            _PlanComparisonCard(
                              title: 'Current Plan • Free',
                              badge: 'ACTIVE',
                              isPro: false,
                              items: [
                                const _PlanFeatureItem(
                                  icon: Icons.card_giftcard_rounded,
                                  text:
                                      '${AppConstants.starterFreeTokens} starter tokens + ${AppConstants.dailyCreditDeposit} daily free',
                                ),
                                _PlanFeatureItem(
                                  icon: Icons.play_circle_outline_rounded,
                                  text:
                                      'Earn +${TokenCostPolicy.watchAdRewardTokens} tokens per ad (up to ${state.maxDailyAds} ads/day)',
                                ),
                                const _PlanFeatureItem(
                                  icon: Icons.translate_rounded,
                                  text:
                                      'Multi-language Bitz AI & instant translate',
                                ),
                                const _PlanFeatureItem(
                                  icon: Icons.campaign_outlined,
                                  text: 'Includes ads',
                                ),
                                const _PlanFeatureItem(
                                  icon: Icons.hd_rounded,
                                  text: '1080p HD export & creator templates',
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Center(
                              child: TextButton.icon(
                                onPressed: state.isPurchasing
                                    ? null
                                    : () => context.read<CreditsBloc>().add(
                                        const RestorePurchasesRequested(),
                                      ),
                                icon: const Icon(
                                  Icons.restore_rounded,
                                  size: 17,
                                  color: AppColors.textSecondary,
                                ),
                                label: const Text(
                                  'Restore Purchases',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.borderSubtle,
                                ),
                              ),
                              child: const Wrap(
                                alignment: WrapAlignment.spaceEvenly,
                                spacing: 14,
                                runSpacing: 8,
                                children: [
                                  _TrustBadge(
                                    icon: Icons.event_available_rounded,
                                    label: 'Cancel anytime',
                                  ),
                                  _TrustBadge(
                                    icon: Icons.verified_user_rounded,
                                    label: 'Safe & Secure',
                                  ),
                                  _TrustBadge(
                                    icon: Icons.currency_rupee_rounded,
                                    label: 'Easy Refund',
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (!state.isProActive)
                      Container(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                        decoration: const BoxDecoration(
                          color: AppColors.bottomNav,
                          border: Border(
                            top: BorderSide(color: AppColors.borderSubtle),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed:
                                        state.isWatchingAd ||
                                            state.isPurchasing ||
                                            state.remainingAdsToday <= 0
                                        ? null
                                        : () {
                                            context.read<CreditsBloc>().add(
                                              const ClaimBonusAdCreditsRequested(),
                                            );
                                          },
                                    icon: state.isWatchingAd
                                        ? const SizedBox(
                                            width: 15,
                                            height: 15,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: AppColors.goldBright,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.play_circle_outline_rounded,
                                            size: 18,
                                            color: AppColors.goldBright,
                                          ),
                                    label: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        state.remainingAdsToday <= 0
                                            ? 'Ad Limit'
                                            : '+${TokenCostPolicy.watchAdRewardTokens} Tokens',
                                        maxLines: 1,
                                        softWrap: false,
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.goldBright,
                                      side: const BorderSide(
                                        color: AppColors.gold,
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
                                  flex: 2,
                                  child: ElevatedButton(
                                    onPressed: state.isPurchasing
                                        ? null
                                        : () {
                                            context.read<CreditsBloc>().add(
                                              PurchaseProductRequested(
                                                selectedProductId,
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
                                    child: state.isPurchasing
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.2,
                                              color: AppColors.onAccent,
                                            ),
                                          )
                                        : FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              'Get Pro • $planPriceLabel',
                                              maxLines: 1,
                                              softWrap: false,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({
    required this.title,
    required this.price,
    required this.originalPrice,
    required this.discountBadge,
    required this.period,
    required this.selected,
    required this.onTap,
    this.secondaryBadge,
  });

  final String title;
  final String price;
  final String originalPrice;
  final String discountBadge;
  final String period;
  final String? secondaryBadge;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.gold.withValues(alpha: 0.14)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.goldBright : AppColors.border,
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  title,
                  style: AppTextStyles.rowTitle.copyWith(
                    color: selected
                        ? AppColors.goldBright
                        : AppColors.textPrimary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.emerald.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    discountBadge,
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: AppColors.emeraldBright,
                    ),
                  ),
                ),
                if (secondaryBadge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      secondaryBadge!,
                      style: const TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.goldBright,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  price,
                  style: AppTextStyles.heroTitle.copyWith(fontSize: 22),
                ),
                Text(
                  originalPrice,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textMuted,
                    decoration: TextDecoration.lineThrough,
                    decorationColor: AppColors.redBright,
                    decorationThickness: 2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            Text(period, style: AppTextStyles.caption),
          ],
        ),
      ),
    );
  }
}

class _PlanFeatureItem {
  const _PlanFeatureItem({required this.icon, required this.text});

  final IconData icon;
  final String text;
}

class _PlanComparisonCard extends StatelessWidget {
  const _PlanComparisonCard({
    required this.title,
    required this.badge,
    required this.isPro,
    required this.items,
  });

  final String title;
  final String badge;
  final bool isPro;
  final List<_PlanFeatureItem> items;

  @override
  Widget build(BuildContext context) {
    final accent = isPro ? AppColors.goldBright : AppColors.emeraldBright;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isPro
            ? AppColors.gold.withValues(alpha: 0.08)
            : AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isPro
              ? AppColors.gold.withValues(alpha: 0.42)
              : AppColors.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyles.rowTitle.copyWith(
                    color: isPro ? AppColors.goldBright : AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: accent,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  items[i].icon,
                  size: 16,
                  color: isPro ? AppColors.goldBright : AppColors.textSecondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    items[i].text,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TrustBadge extends StatelessWidget {
  const _TrustBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppColors.emeraldBright),
        const SizedBox(width: 5),
        Text(
          label,
          style: AppTextStyles.caption.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
