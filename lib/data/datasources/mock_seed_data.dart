import '../../domain/entities/ai_model_info.dart';
import '../../domain/entities/caption_cue.dart';
import '../../domain/entities/caption_project.dart';
import '../../domain/entities/caption_style_config.dart';

/// Rich mock seed data tailored for UI verification across all CapBitz screens.
abstract final class MockSeedData {
  static List<AiModelInfo> initialModels() => const [
    AiModelInfo(
      id: 'tiny-q5_0',
      fileName: 'ggml-tiny-q5_0.bin',
      title: 'Tiny Q5 (Ultra-Light)',
      subtitle: 'Fastest lightweight engine for quick reels & low-RAM phones.',
      badgeLabel: 'LIGHT',
      sizeMb: 32.0,
      recommendedForIndic: false,
      isPaidPro: false,
    ),
    AiModelInfo(
      id: 'base-q5_0',
      fileName: 'ggml-base-q5_0.bin',
      title: 'Base Q5 (Standard)',
      subtitle:
          'Balanced speed & accuracy for English and everyday global reels.',
      badgeLabel: 'NORMAL',
      sizeMb: 60.0,
      recommendedForIndic: false,
      isPaidPro: false,
      status: AiModelDownloadStatus.downloaded,
      progress: 1.0,
      downloadedMb: 60.0,
      localPath: '/local/models/ggml-base-q5_0.bin',
    ),
    AiModelInfo(
      id: 'small-q5_0',
      fileName: 'ggml-small-q5_0.bin',
      title: 'Small Q5 (Hindi & Indic Pro)',
      subtitle:
          'Pro accuracy for Hindi, Marathi, Tamil, Telugu, Bengali & accents.',
      badgeLabel: 'PRO',
      sizeMb: 190.0,
      recommendedForIndic: true,
      isPaidPro: true,
      priceLabel: '₹149 / mo or Pro',
    ),
    AiModelInfo(
      id: 'medium-q5_0',
      fileName: 'ggml-medium-q5_0.bin',
      title: 'Studio Medium Q5 (Ultra Pro)',
      subtitle:
          'Studio-grade precision for noisy backgrounds, podcasts & mixed Hinglish.',
      badgeLabel: 'PRO+',
      sizeMb: 515.0,
      recommendedForIndic: true,
      isPaidPro: true,
      priceLabel: '₹249 / mo or Pro',
    ),
  ];

  static List<MediaVideoItem> galleryVideos() => const [
    MediaVideoItem(
      id: 'vid_1',
      title: '11,000 Volts Safety Reel',
      filePath: '/storage/emulated/0/Movies/11000_volts_reel.mp4',
      durationMs: 49000,
      width: 1080,
      height: 1920,
      sceneKind: MockSceneKind.stormyPowerline,
      suggestedLanguageCode: 'hi',
    ),
    MediaVideoItem(
      id: 'vid_2',
      title: 'AI Creator Workflow Hook',
      filePath: '/storage/emulated/0/DCIM/Camera/creator_hook.mp4',
      durationMs: 34000,
      width: 1080,
      height: 1920,
      sceneKind: MockSceneKind.techPodcast,
      suggestedLanguageCode: 'en',
    ),
    MediaVideoItem(
      id: 'vid_3',
      title: 'Mumbai Monsoon Vlog',
      filePath: '/storage/emulated/0/DCIM/Camera/mumbai_vlog.mp4',
      durationMs: 62000,
      width: 1080,
      height: 1920,
      sceneKind: MockSceneKind.streetVlog,
      suggestedLanguageCode: 'hi',
    ),
    MediaVideoItem(
      id: 'vid_4',
      title: 'Studio Setup Tour 2026',
      filePath: '/storage/emulated/0/Movies/studio_tour.mp4',
      durationMs: 41000,
      width: 1920,
      height: 1080,
      sceneKind: MockSceneKind.productLaunch,
      suggestedLanguageCode: 'en',
    ),
    MediaVideoItem(
      id: 'vid_5',
      title: 'Morning Focus Hindi Short',
      filePath: '/storage/emulated/0/Movies/morning_hindi.mp4',
      durationMs: 28000,
      width: 1080,
      height: 1920,
      sceneKind: MockSceneKind.hindiMotivation,
      suggestedLanguageCode: 'hi',
    ),
    MediaVideoItem(
      id: 'vid_6',
      title: 'Quick Masala Chai Recipe',
      filePath: '/storage/emulated/0/Movies/chai_reel.mp4',
      durationMs: 38000,
      width: 1080,
      height: 1920,
      sceneKind: MockSceneKind.cookingReel,
      suggestedLanguageCode: 'hi',
    ),
    MediaVideoItem(
      id: 'vid_7',
      title: 'Desk Audio Test Clip',
      filePath: '/storage/emulated/0/Movies/desk_test.mp4',
      durationMs: 19000,
      width: 1920,
      height: 1080,
      sceneKind: MockSceneKind.techPodcast,
      suggestedLanguageCode: 'en',
    ),
    MediaVideoItem(
      id: 'vid_8',
      title: 'Silent Drone B-Roll',
      filePath: '/storage/emulated/0/Movies/silent_broll.mp4',
      durationMs: 15000,
      width: 1080,
      height: 1920,
      sceneKind: MockSceneKind.streetVlog,
      suggestedLanguageCode: 'auto',
      hasAudioTrack: false,
    ),
  ];

  static List<CaptionCue> cuesForLanguage({
    required String languageCode,
    required CaptionDensity density,
    required int durationMs,
  }) {
    final isHinglish = languageCode == 'hinglish';
    final isDevanagari = languageCode == 'hi' || languageCode == 'mr';

    if (density == CaptionDensity.standardSubtitles) {
      final lines = isDevanagari
          ? [
              'मान लीजिए बारिश में 11,000 वोल्ट का तार टूट जाए',
              'तो सबसे पहले कम से कम 35 फीट की दूरी बनाएं',
              'कभी भी सीधे कदम रखकर बाहर न भागें',
              'दोनों पैर मिलाकर छोटे-छोटे कदम से दूर हटें',
              'सुरक्षा नियमों को शेयर करें और सतर्क रहें',
            ]
          : isHinglish
          ? [
              'Maan lijiye baarish mein 11,000 volts ka wire gir gaya',
              'Toh turant kam se kam 35 feet door hat jaaiye',
              'Kabhi bhi seedhe bade kadam rakhkar mat bhaagiye',
              'Dono pair milakar chhote steps se safe zone mein aayein',
              'Share this safety reel to save someone today',
            ]
          : [
              'Stop wasting hours typing subtitles manually by hand',
              'CapBitz AI creates studio captions in seconds on your phone',
              'Daily free tokens, Pro Indic models & crisp Hindi fonts',
              'Pick a Reels preset and fine-tune every word timing',
              'Export crisp 1080p MP4 straight to your gallery in seconds',
            ];

      return _distributeLines(lines, durationMs);
    }

    if (isHinglish) {
      return stormSafetyHinglishCues();
    }

    final chunks = isDevanagari
        ? [
            'मान लीजिए',
            'बारिश में आज',
            '11,000 वोल्ट तार',
            'सड़क पर गिरा',
            'तुरंत रुक जाइए',
            '35 फीट दूर',
            'छोटे कदम रखें',
            'बिल्कुल न दौड़ें',
            'सुरक्षित रहें हमेशा',
          ]
        : [
            'Stop typing',
            'manual captions',
            'CapBitz builds',
            'smart AI captions',
            'right on phone',
            'Daily free tokens',
            'Hindi & 99 langs',
            'Word pop styles',
            'Export crisp 1080p',
          ];

    return _distributeLines(chunks, durationMs);
  }

  static List<CaptionCue> stormSafetyHinglishCues() {
    const raw = [
      (0, 2400, 'Maan lijiye baarish mein'),
      (2400, 5200, '11,000 volts ka taar'),
      (5200, 8200, 'paani mein gir jaaye'),
      (8200, 11400, 'toh kabhi bhaagna mat'),
      (11400, 14800, 'step potential shock'),
      (14800, 18500, 'jaanlewa ho sakta hai'),
      (18500, 22400, '35 feet door rahein'),
      (22400, 26500, 'aur chhote steps lein'),
    ];
    return [
      for (var i = 0; i < raw.length; i++)
        CaptionCue(
          id: 'cue_storm_$i',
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

  static List<CaptionCue> _distributeLines(List<String> lines, int durationMs) {
    final total = durationMs.clamp(6000, 600000);
    final step = (total * 0.86 / lines.length).round().clamp(1200, 6000);
    final result = <CaptionCue>[];
    var cursor = 400;
    for (var i = 0; i < lines.length; i++) {
      final end = (cursor + step).clamp(cursor + 800, total);
      result.add(
        CaptionCue(
          id: 'cue_${DateTime.now().microsecondsSinceEpoch}_$i',
          startMs: cursor,
          endMs: end,
          text: lines[i],
          words: CaptionCue.estimateWordTimings(
            text: lines[i],
            startMs: cursor,
            endMs: end,
          ),
        ),
      );
      cursor = end;
      if (cursor >= total - 300) break;
    }
    return result;
  }

  static List<CaptionProject> initialProjects() {
    final now = DateTime.now();
    return [
      CaptionProject(
        id: 'proj_1',
        title: '11,000 Volts Safety Reel',
        videoPath: '/storage/emulated/0/Movies/11000_volts_reel.mp4',
        durationMs: 49000,
        width: 1080,
        height: 1920,
        languageCode: 'hi',
        density: CaptionDensity.shortFormReels,
        modelId: 'small-q5_0',
        cues: stormSafetyHinglishCues(),
        style: CaptionStyleConfig.forPreset(CaptionPreset.pillBackground),
        lastEdited: now.subtract(const Duration(minutes: 25)),
        sceneKind: MockSceneKind.stormyPowerline,
        headlineBanner: '11,000 VOLTS',
      ),
      CaptionProject(
        id: 'proj_2',
        title: 'Creator AI Workflow Hook',
        videoPath: '/storage/emulated/0/DCIM/Camera/creator_hook.mp4',
        durationMs: 34000,
        width: 1080,
        height: 1920,
        languageCode: 'en',
        density: CaptionDensity.shortFormReels,
        modelId: 'base-q5_0',
        cues: cuesForLanguage(
          languageCode: 'en',
          density: CaptionDensity.shortFormReels,
          durationMs: 34000,
        ),
        style: CaptionStyleConfig.forPreset(CaptionPreset.activeWordHighlight),
        lastEdited: now.subtract(const Duration(hours: 3)),
        sceneKind: MockSceneKind.techPodcast,
      ),
      CaptionProject(
        id: 'proj_3',
        title: 'Mumbai Monsoon Vlog',
        videoPath: '/storage/emulated/0/DCIM/Camera/mumbai_vlog.mp4',
        durationMs: 62000,
        width: 1080,
        height: 1920,
        languageCode: 'hi',
        density: CaptionDensity.standardSubtitles,
        modelId: 'small-q5_0',
        cues: cuesForLanguage(
          languageCode: 'hi',
          density: CaptionDensity.standardSubtitles,
          durationMs: 62000,
        ),
        style: CaptionStyleConfig.forPreset(CaptionPreset.boldPopIn),
        lastEdited: now.subtract(const Duration(days: 1)),
        sceneKind: MockSceneKind.streetVlog,
      ),
      CaptionProject(
        id: 'proj_4',
        title: 'Studio Setup Tour 2026',
        videoPath: '/storage/emulated/0/Movies/studio_tour.mp4',
        durationMs: 41000,
        width: 1920,
        height: 1080,
        languageCode: 'en',
        density: CaptionDensity.standardSubtitles,
        modelId: 'base-q5_0',
        cues: cuesForLanguage(
          languageCode: 'en',
          density: CaptionDensity.standardSubtitles,
          durationMs: 41000,
        ),
        style: CaptionStyleConfig.forPreset(CaptionPreset.minimalClassic),
        lastEdited: now.subtract(const Duration(days: 3)),
        sceneKind: MockSceneKind.productLaunch,
      ),
    ];
  }
}
