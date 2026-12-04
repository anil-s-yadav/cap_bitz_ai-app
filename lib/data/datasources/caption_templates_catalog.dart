import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../domain/entities/caption_cue.dart';
import '../../domain/entities/caption_style_config.dart';
import '../../domain/entities/caption_template_item.dart';
import '../../domain/entities/media_video_item.dart';

/// Curated CapBitz creator templates with exact speech-synced word timings
/// matched 1-to-1 against their bundled preview audio clips.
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
      sampleCues: [
        _cue('aw_1', 0, 1960, 'Watch every word pop', const [
          ('Watch', 320, 605),
          ('every', 605, 890),
          ('word', 890, 1165),
          ('pop', 1165, 1960),
        ]),
        _cue('aw_2', 1960, 3196, 'live on the beat', const [
          ('live', 1960, 2155),
          ('on', 2155, 2290),
          ('the', 2290, 2370),
          ('beat', 2370, 2816),
        ]),
      ],
      durationMs: 3196,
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
      sampleCues: [
        _cue('bp_1', 0, 1850, 'STOP SCROLLING NOW', const [
          ('STOP', 320, 680),
          ('SCROLLING', 680, 1175),
          ('NOW', 1175, 1850),
        ]),
        _cue('bp_2', 1850, 3364, 'MAKE EVERY HOOK POP', const [
          ('MAKE', 1850, 2095),
          ('EVERY', 2095, 2410),
          ('HOOK', 2410, 2630),
          ('POP', 2630, 2984),
        ]),
      ],
      durationMs: 3364,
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
      sampleCues: [
        _cue('pc_1', 0, 1930, 'Clean rounded cards', const [
          ('Clean', 320, 635),
          ('rounded', 635, 1035),
          ('cards', 1035, 1930),
        ]),
        _cue('pc_2', 1930, 4006, 'stay readable on bright video', const [
          ('stay', 1930, 2235),
          ('readable', 2235, 2660),
          ('on', 2660, 2850),
          ('bright', 2850, 3135),
          ('video', 3135, 3626),
        ]),
      ],
      durationMs: 4006,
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
      sampleCues: [
        _cue('hi_1', 0, 1970, 'Hindi Tamil Telugu', const [
          ('Hindi', 320, 640),
          ('Tamil', 640, 1005),
          ('Telugu', 1005, 1970),
        ]),
        _cue('hi_2', 1970, 3803, 'crystal clear captions', const [
          ('crystal', 1970, 2365),
          ('clear', 2365, 2680),
          ('captions', 2680, 3423),
        ]),
      ],
      durationMs: 3803,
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
      sampleCues: [
        _cue('sv_1', 0, 2245, 'City lights moving fast', const [
          ('City', 320, 650),
          ('lights', 650, 990),
          ('moving', 990, 1355),
          ('fast', 1355, 2245),
        ]),
        _cue('sv_2', 2245, 4088, 'crisp travel captions', const [
          ('crisp', 2245, 2595),
          ('travel', 2595, 2980),
          ('captions', 2980, 3708),
        ]),
      ],
      durationMs: 4088,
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
      sampleCues: [
        _cue('mc_1', 0, 2535, 'Subtle cinema subtitles', const [
          ('Subtle', 330, 735),
          ('cinema', 735, 1190),
          ('subtitles', 1190, 2535),
        ]),
        _cue('mc_2', 2535, 4602, 'anchored cleanly at the bottom', const [
          ('anchored', 2535, 2960),
          ('cleanly', 2960, 3430),
          ('at', 3430, 3580),
          ('the', 3580, 3675),
          ('bottom', 3675, 4222),
        ]),
      ],
      durationMs: 4602,
      audioAssetPath: 'assets/audio/tpl_minimal_classic.wav',
      languageCode: 'en',
      density: CaptionDensity.standardSubtitles,
      accentColor: const Color(0xFFD8DEE9),
    ),
  ];

  static CaptionCue _cue(
    String id,
    int startMs,
    int endMs,
    String text,
    List<(String word, int start, int end)> wordSpans,
  ) {
    return CaptionCue(
      id: id,
      startMs: startMs,
      endMs: endMs,
      text: text,
      words: [
        for (final span in wordSpans)
          WordTiming(word: span.$1, startMs: span.$2, endMs: span.$3),
      ],
    );
  }
}
