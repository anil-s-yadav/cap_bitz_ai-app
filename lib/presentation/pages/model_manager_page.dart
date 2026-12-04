import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../domain/entities/ai_model_info.dart';
import '../blocs/credits/credits_bloc.dart';
import '../blocs/model_manager/model_manager_bloc.dart';
import '../blocs/navigation/navigation_cubit.dart';
import '../widgets/premium_sheet.dart';

/// Studio-lit AI Speech Model Manager with understated smoked-glass tier cards
/// (Emerald Light, Crimson Normal, Champagne Gold Pro).
class ModelManagerPage extends StatelessWidget {
  const ModelManagerPage({super.key, this.isFirstLaunch = false});

  final bool isFirstLaunch;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          // Subtle, controlled studio top-down spotlight (no harsh neon blobs)
          Positioned(
            top: -110,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Container(
                height: 340,
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.2),
                    radius: 0.95,
                    colors: [
                      const Color(0xFFD6B265).withValues(alpha: 0.14),
                      const Color(0xFF282C3C).withValues(alpha: 0.20),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.55, 1.0],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: BlocBuilder<ModelManagerBloc, ModelManagerState>(
              builder: (context, state) {
                return BlocBuilder<CreditsBloc, CreditsState>(
                  builder: (context, creditsState) {
                    return Column(
                      children: [
                        _buildAppBar(context, creditsState),
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                            children: [
                              _buildCleanHeader(context, state, creditsState),
                              const SizedBox(height: 18),
                              if (state.isLoading)
                                const Padding(
                                  padding: EdgeInsets.all(40),
                                  child: Center(
                                    child: CircularProgressIndicator(
                                      color: AppColors.goldBright,
                                    ),
                                  ),
                                )
                              else
                                for (final model in state.models) ...[
                                  _ModelCard(
                                    model: model,
                                    isActive: model.id == state.activeModelId,
                                    hasPaidAccess:
                                        creditsState.hasPaidModelAccess,
                                    isTrialActive:
                                        creditsState.hasTrialAccess &&
                                        !creditsState.isProSubscribed,
                                  ),
                                  const SizedBox(height: 12),
                                ],
                            ],
                          ),
                        ),
                        if (isFirstLaunch)
                          _buildOnboardingFooter(context, state),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppBar(BuildContext context, CreditsState creditsState) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        children: [
          if (!isFirstLaunch)
            IconButton(
              icon: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: AppColors.textPrimary,
                size: 20,
              ),
              onPressed: () => Navigator.of(context).pop(),
            )
          else
            const SizedBox(width: 44),
          const Expanded(
            child: Text(
              'AI Speech Models',
              textAlign: TextAlign.center,
              style: AppTextStyles.screenTitle,
            ),
          ),
          if (isFirstLaunch)
            TextButton(
              onPressed: () {
                context.read<NavigationCubit>().showFirstLaunchOnboarding(
                  false,
                );
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                }
              },
              child: const Text(
                'Close',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            )
          else
            InkWell(
              onTap: () => PremiumSheet.show(context),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  gradient: AppColors.goldBadgeGradient,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  creditsState.isProSubscribed ? 'PRO' : 'Get Pro',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.onAccent,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCleanHeader(
    BuildContext context,
    ModelManagerState state,
    CreditsState creditsState,
  ) {
    final active = creditsState.hasPaidModelAccess;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Choose speed vs studio precision',
                  style: AppTextStyles.body,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${state.availableStorageGb.toStringAsFixed(1)} GB free',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        InkWell(
          onTap: () => PremiumSheet.show(context),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: active
                    ? [
                        const Color(0xFF2B2418).withValues(alpha: 0.78),
                        AppColors.surface.withValues(alpha: 0.90),
                      ]
                    : [
                        const Color(0xFF2E1B20).withValues(alpha: 0.78),
                        AppColors.surface.withValues(alpha: 0.90),
                      ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: active
                    ? const Color(0xFFE6C26A).withValues(alpha: 0.28)
                    : AppColors.redBright.withValues(alpha: 0.28),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  active
                      ? Icons.workspace_premium_rounded
                      : Icons.lock_clock_outlined,
                  size: 18,
                  color: active ? const Color(0xFFF3CF7A) : AppColors.redBright,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    creditsState.isProSubscribed
                        ? 'Pro Plan Active — All Paid Models Unlocked'
                        : creditsState.hasTrialAccess
                        ? '1-Month Free Trial Active (${creditsState.trialDaysRemaining} days left)'
                        : '1-Month Free Trial Ended — Upgrade to Buy Pro Models',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: AppColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOnboardingFooter(BuildContext context, ModelManagerState state) {
    final ready = state.hasAnyDownloadedModel;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: const BoxDecoration(
        color: AppColors.bottomNav,
        border: Border(top: BorderSide(color: AppColors.borderSubtle)),
      ),
      child: ElevatedButton(
        onPressed: ready
            ? () {
                context.read<NavigationCubit>().showFirstLaunchOnboarding(
                  false,
                );
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                }
              }
            : () {
                context.read<ModelManagerBloc>().add(
                  const DownloadModelRequested('base-q5_0'),
                );
              },
        style: ElevatedButton.styleFrom(
          backgroundColor: ready ? AppColors.emeraldBright : AppColors.emerald,
          foregroundColor: ready ? AppColors.onAccent : Colors.white,
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          ready
              ? 'Continue to CapBitz Studio'
              : 'Download Default Base Q5 (~60 MB)',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _ModelWeightVisual {
  const _ModelWeightVisual({
    required this.tierTag,
    required this.icon,
    required this.accentColor,
    required this.mistColor,
  });

  final String tierTag;
  final IconData icon;
  final Color accentColor;
  final Color mistColor;

  factory _ModelWeightVisual.fromModel(AiModelInfo model) {
    if (model.isPaidPro) {
      return _ModelWeightVisual(
        tierTag: model.id == 'medium-q5_0' ? 'PRO+' : 'PRO',
        icon: Icons.workspace_premium_rounded,
        accentColor: const Color(0xFFF3CF7A),
        mistColor: const Color(0xFFD6A33A),
      );
    }
    if (model.sizeMb <= 45) {
      return const _ModelWeightVisual(
        tierTag: 'LIGHT',
        icon: Icons.bolt_rounded,
        accentColor: Color(0xFF4ADE96),
        mistColor: Color(0xFF1DB872),
      );
    }
    return const _ModelWeightVisual(
      tierTag: 'NORMAL',
      icon: Icons.graphic_eq_rounded,
      accentColor: Color(0xFFFB7185),
      mistColor: Color(0xFFE13654),
    );
  }
}

class _ModelCard extends StatelessWidget {
  const _ModelCard({
    required this.model,
    required this.isActive,
    required this.hasPaidAccess,
    required this.isTrialActive,
  });

  final AiModelInfo model;
  final bool isActive;
  final bool hasPaidAccess;
  final bool isTrialActive;

  bool get _isLockedPaid => model.isPaidPro && !hasPaidAccess;

  @override
  Widget build(BuildContext context) {
    final pct = (model.progress * 100).round();
    final visual = _ModelWeightVisual.fromModel(model);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
          if (isActive || model.isPaidPro)
            BoxShadow(
              color: visual.mistColor.withValues(alpha: isActive ? 0.14 : 0.06),
              blurRadius: isActive ? 22 : 16,
              spreadRadius: 0,
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  visual.mistColor.withValues(alpha: isActive ? 0.13 : 0.07),
                  AppColors.surface.withValues(alpha: 0.88),
                  AppColors.surfaceElevated.withValues(alpha: 0.72),
                ],
                stops: const [0.0, 0.45, 1.0],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isActive
                    ? visual.accentColor.withValues(alpha: 0.55)
                    : Colors.white.withValues(alpha: 0.10),
                width: isActive ? 1.2 : 0.9,
              ),
            ),
            child: Stack(
              children: [
                // Subtle internal corner studio light whisper inside frosted glass
                Positioned(
                  top: -42,
                  left: -32,
                  child: IgnorePointer(
                    child: Container(
                      width: 150,
                      height: 130,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            visual.mistColor.withValues(
                              alpha: isActive ? 0.18 : 0.10,
                            ),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              visual.icon,
                              size: 19,
                              color: visual.accentColor,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  model.title,
                                  style: AppTextStyles.sectionTitle,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${visual.tierTag} • ~${model.sizeMb.round()} MB'
                                  '${model.recommendedForIndic ? ' • Indic Pro' : ''}',
                                  style: AppTextStyles.caption.copyWith(
                                    color: visual.accentColor.withValues(
                                      alpha: 0.92,
                                    ),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (isActive)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: visual.accentColor,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Text(
                                'Active',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.onAccent,
                                ),
                              ),
                            )
                          else
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                model.isPaidPro && isTrialActive
                                    ? 'Free 1 Mo'
                                    : visual.tierTag,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: visual.accentColor,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        model.subtitle,
                        style: AppTextStyles.body.copyWith(fontSize: 13),
                      ),
                      const SizedBox(height: 14),
                      if (model.isDownloading) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: model.progress,
                            minHeight: 4.5,
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.09,
                            ),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              visual.accentColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${model.downloadedMb.toStringAsFixed(1)} / ${model.sizeMb.toStringAsFixed(0)} MB ($pct%)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.tabularTimestamp.copyWith(
                                  color: visual.accentColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton(
                              onPressed: () => context
                                  .read<ModelManagerBloc>()
                                  .add(CancelModelDownloadRequested(model.id)),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                minimumSize: const Size(0, 32),
                              ),
                              child: const Text(
                                'Cancel',
                                style: TextStyle(
                                  color: AppColors.redBright,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ] else if (_isLockedPaid)
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => PremiumSheet.show(context),
                            icon: const Icon(
                              Icons.workspace_premium_rounded,
                              size: 18,
                            ),
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Unlock Pro (${model.priceLabel ?? "Premium"})',
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.gold,
                              foregroundColor: AppColors.onAccent,
                              elevation: 0,
                              minimumSize: const Size.fromHeight(42),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        )
                      else if (model.isDownloaded)
                        Row(
                          children: [
                            if (!isActive)
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () => context
                                      .read<ModelManagerBloc>()
                                      .add(ActivateModelRequested(model.id)),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white.withValues(
                                      alpha: 0.92,
                                    ),
                                    foregroundColor: AppColors.onAccent,
                                    elevation: 0,
                                    minimumSize: const Size.fromHeight(40),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: const FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'Set Active',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            else
                              Expanded(
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.check_circle_rounded,
                                      size: 16,
                                      color: visual.accentColor,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        'Selected AI Engine',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.bodyMedium
                                            .copyWith(
                                              color: visual.accentColor,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            const SizedBox(width: 8),
                            IconButton(
                              onPressed: () => context
                                  .read<ModelManagerBloc>()
                                  .add(DeleteModelRequested(model.id)),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: AppColors.textMuted,
                              ),
                              tooltip: 'Delete model file',
                            ),
                          ],
                        )
                      else
                        SizedBox(
                          width: double.infinity,
                          child: TextButton.icon(
                            onPressed: () => context
                                .read<ModelManagerBloc>()
                                .add(DownloadModelRequested(model.id)),
                            icon: const Icon(Icons.download_rounded, size: 18),
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Download (~${model.sizeMb.round()} MB)',
                              ),
                            ),
                            style: TextButton.styleFrom(
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.08,
                              ),
                              foregroundColor: AppColors.textPrimary,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              minimumSize: const Size.fromHeight(42),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.14),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
