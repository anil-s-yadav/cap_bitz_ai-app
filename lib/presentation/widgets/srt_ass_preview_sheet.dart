import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/subtitle_formatter.dart';
import '../../domain/entities/caption_project.dart';

/// Modal sheet showing live generated `.srt` and `.ass` subtitle files.
class SrtAssPreviewSheet extends StatefulWidget {
  const SrtAssPreviewSheet({super.key, required this.project});

  final CaptionProject project;

  static Future<void> show(
    BuildContext context, {
    required CaptionProject project,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bottomSheet,
      builder: (_) => SrtAssPreviewSheet(project: project),
    );
  }

  @override
  State<SrtAssPreviewSheet> createState() => _SrtAssPreviewSheetState();
}

class _SrtAssPreviewSheetState extends State<SrtAssPreviewSheet> {
  bool _showAss = false;

  @override
  Widget build(BuildContext context) {
    final content = _showAss
        ? SubtitleFormatter.toAss(
            cues: widget.project.cues,
            style: widget.project.style,
            videoWidth: widget.project.width,
            videoHeight: widget.project.height,
          )
        : SubtitleFormatter.toSrt(
            widget.project.cues,
            uppercase: widget.project.style.isUppercase,
          );

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      maxChildSize: 0.92,
      builder: (context, scrollController) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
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
              const SizedBox(height: 12),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Subtitle File Output',
                      style: AppTextStyles.sheetTitle,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.copy_rounded,
                      color: AppColors.goldBright,
                    ),
                    tooltip: 'Copy subtitle content',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: content));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Copied ${_showAss ? ".ASS" : ".SRT"} content',
                          ),
                        ),
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: AppColors.iconMuted),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.segmentedTrack,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _SegmentButton(
                        label: '.SRT (Standard)',
                        active: !_showAss,
                        onTap: () => setState(() => _showAss = false),
                      ),
                    ),
                    Expanded(
                      child: _SegmentButton(
                        label: '.ASS (Styled Burn-In)',
                        active: _showAss,
                        onTap: () => setState(() => _showAss = true),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: SingleChildScrollView(
                    controller: scrollController,
                    child: SelectableText(
                      content,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: active ? AppColors.segmentedActive : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: AppTextStyles.caption.copyWith(
            color: active ? AppColors.textPrimary : AppColors.textMuted,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
