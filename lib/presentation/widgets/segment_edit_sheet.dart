import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/duration_formatter.dart';
import '../../domain/entities/caption_cue.dart';

/// Modal sheet for inline text editing, timing nudges, split, merge & delete.
class SegmentEditSheet extends StatefulWidget {
  const SegmentEditSheet({
    super.key,
    required this.cue,
    required this.maxDurationMs,
    required this.canMergeNext,
    required this.onSave,
    required this.onSplit,
    required this.onMergeNext,
    required this.onDelete,
  });

  final CaptionCue cue;
  final int maxDurationMs;
  final bool canMergeNext;
  final void Function(String text, int startMs, int endMs) onSave;
  final VoidCallback onSplit;
  final VoidCallback onMergeNext;
  final VoidCallback onDelete;

  static Future<void> show(
    BuildContext context, {
    required CaptionCue cue,
    required int maxDurationMs,
    required bool canMergeNext,
    required void Function(String text, int startMs, int endMs) onSave,
    required VoidCallback onSplit,
    required VoidCallback onMergeNext,
    required VoidCallback onDelete,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bottomSheet,
      builder: (_) => SegmentEditSheet(
        cue: cue,
        maxDurationMs: maxDurationMs,
        canMergeNext: canMergeNext,
        onSave: onSave,
        onSplit: onSplit,
        onMergeNext: onMergeNext,
        onDelete: onDelete,
      ),
    );
  }

  @override
  State<SegmentEditSheet> createState() => _SegmentEditSheetState();
}

class _SegmentEditSheetState extends State<SegmentEditSheet> {
  late final TextEditingController _controller;
  late int _startMs;
  late int _endMs;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.cue.text);
    _startMs = widget.cue.startMs;
    _endMs = widget.cue.endMs;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _canSplit =>
      _controller.text.trim().split(RegExp(r'\s+')).length >= 2;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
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
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Edit Caption Cue',
                  style: AppTextStyles.sheetTitle,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, color: AppColors.error),
                tooltip: 'Delete segment',
                onPressed: () {
                  widget.onDelete();
                  Navigator.of(context).pop();
                },
              ),
              IconButton(
                icon: const Icon(Icons.close, color: AppColors.iconMuted),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _controller,
            maxLines: 3,
            minLines: 2,
            autofocus: true,
            style: AppTextStyles.rowTitle.copyWith(fontSize: 16),
            decoration: InputDecoration(
              filled: true,
              fillColor: AppColors.surface,
              hintText: 'Caption text...',
              hintStyle: AppTextStyles.body,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.emeraldBright),
              ),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _TimeAdjuster(
                  label: 'Start',
                  timeMs: _startMs,
                  onMinus: () => setState(() {
                    _startMs = (_startMs - 150).clamp(0, _endMs - 250);
                  }),
                  onPlus: () => setState(() {
                    _startMs = (_startMs + 150).clamp(0, _endMs - 250);
                  }),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _TimeAdjuster(
                  label: 'End',
                  timeMs: _endMs,
                  onMinus: () => setState(() {
                    _endMs = (_endMs - 150).clamp(
                      _startMs + 250,
                      widget.maxDurationMs,
                    );
                  }),
                  onPlus: () => setState(() {
                    _endMs = (_endMs + 150).clamp(
                      _startMs + 250,
                      widget.maxDurationMs,
                    );
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _canSplit
                      ? () {
                          widget.onSave(_controller.text, _startMs, _endMs);
                          widget.onSplit();
                          Navigator.of(context).pop();
                        }
                      : null,
                  icon: const Icon(Icons.call_split_rounded, size: 17),
                  label: const Text('Split'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: widget.canMergeNext
                      ? () {
                          widget.onSave(_controller.text, _startMs, _endMs);
                          widget.onMergeNext();
                          Navigator.of(context).pop();
                        }
                      : null,
                  icon: const Icon(Icons.merge_type_rounded, size: 17),
                  label: const Text('Merge Next'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            onPressed: () {
              widget.onSave(_controller.text, _startMs, _endMs);
              Navigator.of(context).pop();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.emeraldBright,
              foregroundColor: AppColors.onAccent,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Apply Changes',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeAdjuster extends StatelessWidget {
  const _TimeAdjuster({
    required this.label,
    required this.timeMs,
    required this.onMinus,
    required this.onPlus,
  });

  final String label;
  final int timeMs;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Text(label, style: AppTextStyles.caption),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              InkWell(
                onTap: onMinus,
                borderRadius: BorderRadius.circular(6),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.remove,
                    size: 16,
                    color: AppColors.goldBright,
                  ),
                ),
              ),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    DurationFormatter.formatAss(timeMs),
                    style: AppTextStyles.tabularTimestamp,
                  ),
                ),
              ),
              InkWell(
                onTap: onPlus,
                borderRadius: BorderRadius.circular(6),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.add, size: 16, color: AppColors.goldBright),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
