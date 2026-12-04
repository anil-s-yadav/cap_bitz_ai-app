import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../blocs/credits/credits_bloc.dart';
import '../blocs/model_manager/model_manager_bloc.dart';

/// Top-left pill indicator showing active AI model followed by amber credit tokens.
class ActiveModelPill extends StatelessWidget {
  const ActiveModelPill({
    super.key,
    required this.onTap,
    this.showTokens = true,
  });

  final VoidCallback onTap;
  final bool showTokens;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ModelManagerBloc, ModelManagerState>(
      builder: (context, modelState) {
        return BlocBuilder<CreditsBloc, CreditsState>(
          builder: (context, creditsState) {
            final active = modelState.activeModel;
            final label = active != null
                ? _shortModelLabel(active.id)
                : 'Base Q5';

            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfacePill,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        active != null
                            ? Icons.memory_rounded
                            : Icons.download_for_offline_outlined,
                        size: 15,
                        color: active != null
                            ? AppColors.emeraldBright
                            : AppColors.gold,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (showTokens) ...[
                        Container(
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          width: 1,
                          height: 11,
                          color: AppColors.border,
                        ),
                        const Icon(
                          Icons.toll_rounded,
                          size: 14,
                          color: AppColors.gold,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          creditsState.isProSubscribed
                              ? 'PRO'
                              : '${creditsState.credits}',
                          style: AppTextStyles.tabularTimestamp.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.goldBright,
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
      },
    );
  }

  String _shortModelLabel(String id) => switch (id) {
    'base-q5_0' => 'Base Q5',
    'small-q5_0' => 'Small Q5',
    'medium-q5_0' => 'Medium Q5',
    'tiny-q5_0' => 'Tiny Q5',
    _ => id,
  };
}
