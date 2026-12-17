import 'package:flutter/material.dart';

import '../../core/constants/whisper_languages.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../domain/entities/whisper_language.dart';

/// Searchable modal bottom sheet for Auto-Detect + 99 Whisper languages with
/// quick-access pinned Indian & global language chips at the top.
class LanguagePickerSheet extends StatefulWidget {
  const LanguagePickerSheet({super.key, required this.selectedCode});

  final String selectedCode;

  static Future<String?> show(
    BuildContext context, {
    required String selectedCode,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bottomSheet,
      builder: (_) => LanguagePickerSheet(selectedCode: selectedCode),
    );
  }

  @override
  State<LanguagePickerSheet> createState() => _LanguagePickerSheetState();
}

class _LanguagePickerSheetState extends State<LanguagePickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<WhisperLanguage> get _filteredLanguages {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return WhisperLanguages.all;
    return WhisperLanguages.all.where((lang) {
      return lang.name.toLowerCase().contains(q) ||
          lang.nativeName.toLowerCase().contains(q) ||
          lang.code.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredLanguages;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.82,
      minChildSize: 0.55,
      maxChildSize: 0.94,
      builder: (context, scrollController) {
        return Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Video Subtitle Language',
                          style: AppTextStyles.sheetTitle,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Transcribes speech or translates captions into your selected language.',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.emeraldBright,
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
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _query = val),
                style: AppTextStyles.rowTitle,
                decoration: InputDecoration(
                  hintText:
                      'Search Hindi, Hinglish, Marathi, Tamil, English...',
                  hintStyle: AppTextStyles.body.copyWith(
                    color: AppColors.textMuted,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: AppColors.iconMuted,
                  ),
                  filled: true,
                  fillColor: AppColors.surface,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: AppColors.emeraldBright,
                    ),
                  ),
                ),
              ),
            ),
            if (_query.trim().isEmpty) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 38,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: WhisperLanguages.pinned.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final lang = WhisperLanguages.pinned[index];
                    final selected = lang.code == widget.selectedCode;
                    return InkWell(
                      onTap: () => Navigator.of(context).pop(lang.code),
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? AppColors.emeraldBright.withValues(alpha: 0.16)
                              : AppColors.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: selected
                                ? AppColors.emeraldBright
                                : AppColors.border,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              lang.nativeName == lang.name
                                  ? lang.name
                                  : '${lang.name} • ${lang.nativeName}',
                              style: AppTextStyles.caption.copyWith(
                                color: selected
                                    ? AppColors.emeraldBright
                                    : AppColors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 10),
            const Divider(height: 1, color: AppColors.divider),
            Expanded(
              child: ListView.separated(
                controller: scrollController,
                itemCount: filtered.length,
                separatorBuilder: (_, _) =>
                    const Divider(height: 1, color: AppColors.divider),
                itemBuilder: (context, index) {
                  final lang = filtered[index];
                  final selected = lang.code == widget.selectedCode;
                  return ListTile(
                    onTap: () => Navigator.of(context).pop(lang.code),
                    title: Text(
                      lang.name,
                      style: AppTextStyles.rowTitle.copyWith(
                        color: selected
                            ? AppColors.emeraldBright
                            : AppColors.textPrimary,
                      ),
                    ),
                    subtitle: lang.nativeName != lang.name
                        ? Text(lang.nativeName, style: AppTextStyles.caption)
                        : null,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Text(
                            lang.code.toUpperCase(),
                            style: AppTextStyles.caption.copyWith(
                              fontSize: 10,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        if (selected) ...[
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.emeraldBright,
                            size: 20,
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
