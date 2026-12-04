import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../domain/entities/caption_cue.dart';
import '../../domain/entities/caption_style_config.dart';
import '../../domain/entities/caption_template_item.dart';
import '../../domain/entities/media_video_item.dart';

/// Curated CapBitz creator templates with synchronized word timings & audio clips.
abstract final class CaptionTemplatesCatalog {
  static List<CaptionTemplateItem> get all => [
    CaptionTemplateItem(
      id: 'tpl_active_word',
      title: 'Active Word Pop',
      subtitle: 'Word-by-word gold highlight with punchy zoom synced to beat',
      badgeLabel: 'WORD SYNC',
      category: CaptionTemplateCategory.activeWord,
      sceneKind: MockSceneKind.productLaunch,
      style: CaptionStyleConfig.forPreset(CaptionPreset.activeWordHighlight),
      sampleCues: _buildCues('aw', const [
        (150, 2550, 'Watch every word pop'),
        (2550, 5150, 'live on studio beat'),
      ]),
      durationMs: 5200,
      audioAssetPath: 'assets/audio/tpl_active_word.wav',
      languageCode: 'en',
      density: CaptionDensity.shortFormReels,
      accentColor: AppColors.goldBright,
    ),
    CaptionTemplateItem(
      id: 'tpl_bold_pop',
      title: 'Bold Pop-In Hook',
      subtitle:
          'Top-anchored bold gold headline for high-retention Reel openers',
      badgeLabel: 'TOP HOOK',
      category: CaptionTemplateCategory.boldHook,
      sceneKind: MockSceneKind.stormyPowerline,
      style: CaptionStyleConfig.forPreset(CaptionPreset.boldPopIn),
      sampleCues: _buildCues('bp', const [
        (150, 2350, 'STOP SCROLLING NOW'),
        (2350, 5150, 'MAKE EVERY HOOK STAND OUT'),
      ]),
      durationMs: 5200,
      audioAssetPath: 'assets/audio/tpl_bold_pop.wav',
      languageCode: 'en',
      density: CaptionDensity.shortFormReels,
      accentColor: AppColors.emeraldBright,
    ),
    CaptionTemplateItem(
      id: 'tpl_pill_cinema',
      title: 'Pill Card Studio',
      subtitle: 'High-contrast rounded dark pill with glowing active word cue',
      badgeLabel: 'PILL BG',
      category: CaptionTemplateCategory.pillCard,
      sceneKind: MockSceneKind.techPodcast,
      style: CaptionStyleConfig.forPreset(CaptionPreset.pillBackground),
      sampleCues: _buildCues('pc', const [
        (150, 2600, 'Clean rounded cards'),
        (2600, 5150, 'readable over bright video'),
      ]),
      durationMs: 5200,
      audioAssetPath: 'assets/audio/tpl_pill_cinema.wav',
      languageCode: 'en',
      density: CaptionDensity.shortFormReels,
      accentColor: AppColors.emeraldBright,
    ),
    CaptionTemplateItem(
      id: 'tpl_hindi_indic',
      title: 'Hindi & Indic Pro',
      subtitle: 'Crisp Devanagari & Indic typography with warm studio pill',
      badgeLabel: 'हिंदी / INDIC',
      category: CaptionTemplateCategory.hindiIndic,
      sceneKind: MockSceneKind.hindiMotivation,
      style: CaptionStyleConfig.forPreset(CaptionPreset.pillBackground)
          .copyWith(
            fontSize: 22,
            highlightColor: AppColors.goldBright,
            backgroundOpacity: 0.84,
            verticalPosition: 0.72,
          ),
      sampleCues: _buildCues('hi', const [
        (150, 2550, 'हर कहानी को बनाएं'),
        (2550, 5150, 'क्रिस्टल क्लियर कैप्शन'),
      ]),
      durationMs: 5200,
      audioAssetPath: 'assets/audio/tpl_hindi_indic.wav',
      languageCode: 'hi',
      density: CaptionDensity.shortFormReels,
      accentColor: AppColors.redBright,
    ),
    CaptionTemplateItem(
      id: 'tpl_street_vlog',
      title: 'Neon Street Vlog',
      subtitle:
          'Vibrant rose highlight tuned for fast travel cuts & night B-roll',
      badgeLabel: 'VLOG FLOW',
      category: CaptionTemplateCategory.activeWord,
      sceneKind: MockSceneKind.streetVlog,
      style: CaptionStyleConfig.forPreset(CaptionPreset.activeWordHighlight)
          .copyWith(
            fontSize: 24,
            textColor: Colors.white,
            highlightColor: AppColors.redBright,
            verticalPosition: 0.75,
          ),
      sampleCues: _buildCues('sv', const [
        (150, 2500, 'City lights moving fast'),
        (2500, 5150, 'word by word captions'),
      ]),
      durationMs: 5200,
      audioAssetPath: 'assets/audio/tpl_street_vlog.wav',
      languageCode: 'en',
      density: CaptionDensity.shortFormReels,
      accentColor: AppColors.redBright,
    ),
    CaptionTemplateItem(
      id: 'tpl_minimal_classic',
      title: 'Minimal Cinema Line',
      subtitle:
          'Subtle wide subtitle typography anchored cleanly at bottom frame',
      badgeLabel: 'CINEMA',
      category: CaptionTemplateCategory.minimal,
      sceneKind: MockSceneKind.cookingReel,
      style: CaptionStyleConfig.forPreset(CaptionPreset.minimalClassic),
      sampleCues: _buildCues('mc', const [
        (150, 2600, 'Subtle cinema subtitles'),
        (2600, 5150, 'anchored cleanly at bottom'),
      ]),
      durationMs: 5200,
      audioAssetPath: 'assets/audio/tpl_minimal_classic.wav',
      languageCode: 'en',
      density: CaptionDensity.standardSubtitles,
      accentColor: const Color(0xFFD8DEE9),
    ),
  ];

  static List<CaptionCue> _buildCues(
    String prefix,
    List<(int start, int end, String text)> raw,
  ) {
    return [
      for (var i = 0; i < raw.length; i++)
        CaptionCue(
          id: '${prefix}_$i',
          startMs: raw[i].$1,
          endMs: raw[i].$2,
          text: raw[i].$3,
          words: CaptionCue.estimateWordTimings(
            text: raw[i].$3,
            startMs: raw[i].$1,
            endMs: raw[i].$2,
          ),
        ),
    ];
  }
}
