import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../domain/entities/caption_cue.dart';
import '../../domain/entities/caption_style_config.dart';
import '../../domain/entities/caption_template_item.dart';
import '../../domain/entities/media_video_item.dart';

/// Curated CapBitz creator templates with exact speech-synced word timings
/// matched 1-to-1 against their compressed M4A preview audio clips.
abstract final class CaptionTemplatesCatalog {
  /// Compact rhythmic beat SFX loop shared across localized template previews
  /// so non-English scripts stay lightweight with zero per-language audio bloat.
  static const String beatSfxAssetPath = 'assets/audio/tpl_beat_sfx.m4a';
  static const int beatSfxDurationMs = 3200;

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
        _cue('aw_2', 1960, 3200, 'live on the beat', const [
          ('live', 1960, 2155),
          ('on', 2155, 2290),
          ('the', 2290, 2370),
          ('beat', 2370, 2820),
        ]),
      ],
      durationMs: 3200,
      audioAssetPath: 'assets/audio/tpl_active_word.m4a',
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
        _cue('bp_2', 1850, 3392, 'MAKE EVERY HOOK POP', const [
          ('MAKE', 1850, 2095),
          ('EVERY', 2095, 2410),
          ('HOOK', 2410, 2630),
          ('POP', 2630, 3000),
        ]),
      ],
      durationMs: 3392,
      audioAssetPath: 'assets/audio/tpl_bold_pop.m4a',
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
        _cue('pc_2', 1930, 4032, 'stay readable on bright video', const [
          ('stay', 1930, 2235),
          ('readable', 2235, 2660),
          ('on', 2660, 2850),
          ('bright', 2850, 3135),
          ('video', 3135, 3650),
        ]),
      ],
      durationMs: 4032,
      audioAssetPath: 'assets/audio/tpl_pill_cinema.m4a',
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
        _cue('hi_2', 1970, 3840, 'crystal clear captions', const [
          ('crystal', 1970, 2365),
          ('clear', 2365, 2680),
          ('captions', 2680, 3450),
        ]),
      ],
      durationMs: 3840,
      audioAssetPath: 'assets/audio/tpl_hindi_indic.m4a',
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
        _cue('sv_2', 2245, 4096, 'crisp travel captions', const [
          ('crisp', 2245, 2595),
          ('travel', 2595, 2980),
          ('captions', 2980, 3720),
        ]),
      ],
      durationMs: 4096,
      audioAssetPath: 'assets/audio/tpl_street_vlog.m4a',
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
        _cue('mc_2', 2535, 4608, 'anchored cleanly at the bottom', const [
          ('anchored', 2535, 2960),
          ('cleanly', 2960, 3430),
          ('at', 3430, 3580),
          ('the', 3580, 3675),
          ('bottom', 3675, 4240),
        ]),
      ],
      durationMs: 4608,
      audioAssetPath: 'assets/audio/tpl_minimal_classic.m4a',
      languageCode: 'en',
      density: CaptionDensity.standardSubtitles,
      accentColor: const Color(0xFFD8DEE9),
    ),
  ];

  static bool supportsLocalizedLoop(String languageCode) =>
      _localizedPreviewLoops.containsKey(languageCode.trim().toLowerCase());

  static List<CaptionTemplateItem> forLanguage(String languageCode) {
    final code = languageCode.trim().toLowerCase();
    final items = List<CaptionTemplateItem>.from(all);
    if (const {
      'hi',
      'mr',
      'ne',
      'sa',
      'ta',
      'te',
      'bn',
      'gu',
      'pa',
      'kn',
      'ml',
    }.contains(code)) {
      items.sort((a, b) {
        if (a.id == 'tpl_hindi_indic') return -1;
        if (b.id == 'tpl_hindi_indic') return 1;
        return 0;
      });
    } else if (code == 'hinglish') {
      items.sort((a, b) {
        if (a.id == 'tpl_active_word') return -1;
        if (b.id == 'tpl_active_word') return 1;
        return 0;
      });
    }
    return items;
  }

  /// Returns a static visual preview cue tailored in [languageCode] for Home
  /// and grid cards, keeping synced voice-demo previews matched to voice audio.
  static CaptionCue localizedPreviewCue(
    CaptionTemplateItem template,
    String languageCode,
  ) {
    final baseCue = template.sampleCues.first;
    final code = languageCode.trim().toLowerCase();
    final pair = _localizedPreviewLoops[code]?[template.id];
    if (pair == null || pair.$1.isEmpty) {
      return baseCue;
    }
    return CaptionCue(
      id: '${baseCue.id}_$code',
      startMs: baseCue.startMs,
      endMs: baseCue.endMs,
      text: pair.$1,
      words: CaptionCue.estimateWordTimings(
        text: pair.$1,
        startMs: baseCue.startMs,
        endMs: baseCue.endMs,
      ),
    );
  }

  /// Returns a 2-cue beat-synced animation loop in [languageCode] paired with
  /// [beatSfxAssetPath] inside the template preview player.
  static List<CaptionCue> localizedLoopCues(
    CaptionTemplateItem template,
    String languageCode,
  ) {
    final code = languageCode.trim().toLowerCase();
    final pair = _localizedPreviewLoops[code]?[template.id];
    if (pair == null) {
      return template.sampleCues;
    }
    return [
      CaptionCue(
        id: '${template.id}_${code}_1',
        startMs: 0,
        endMs: 1600,
        text: pair.$1,
        words: CaptionCue.estimateWordTimings(
          text: pair.$1,
          startMs: 120,
          endMs: 1520,
        ),
      ),
      CaptionCue(
        id: '${template.id}_${code}_2',
        startMs: 1600,
        endMs: beatSfxDurationMs,
        text: pair.$2,
        words: CaptionCue.estimateWordTimings(
          text: pair.$2,
          startMs: 1720,
          endMs: 3120,
        ),
      ),
    ];
  }

  /// Blended Native script + Romanized (English-letter) examples so Indian &
  /// global creators see both native typography and Romanized Reel captions.
  static const Map<String, Map<String, (String, String)>>
  _localizedPreviewLoops = {
    'hi': {
      'tpl_active_word': ('हर शब्द दिखेगा लाइव', 'बीट पर पॉप होगा'),
      'tpl_bold_pop': ('YE HINDI HAI DEKHO', 'REEL HOOK BANAO ABHI'),
      'tpl_pill_cinema': ('साफ और दमदार कैप्शन', 'हर फ्रेम पर स्पष्ट'),
      'tpl_hindi_indic': ('हिंदी • इंग्लिश • प्रो', 'क्रिस्टल क्लियर टेक्स्ट'),
      'tpl_street_vlog': ('Ye Hindi vlog style hai', 'Har cut par crisp text'),
      'tpl_minimal_classic': (
        'सिनेमा जैसा सुंदर टेक्स्ट',
        'नीचे बिल्कुल साफ दिखे',
      ),
    },
    'hinglish': {
      'tpl_active_word': ('Har word pop karega', 'ekdam beat ke saath'),
      'tpl_bold_pop': ('ABHI RUKO DEKHO', 'YE HINDI STYLE HAI'),
      'tpl_pill_cinema': ('Clean aur crisp cards', 'bright video par clear'),
      'tpl_hindi_indic': ('Hinglish aur Indic vibes', 'crystal clear captions'),
      'tpl_street_vlog': ('Ye Hindi vlog hai', 'fast cuts aur glow'),
      'tpl_minimal_classic': (
        'Minimal cinema captions',
        'neeche clean alignment',
      ),
    },
    'mr': {
      'tpl_active_word': ('प्रत्येक शब्द ठळक दिसेल', 'थेट बीटवर पॉप होईल'),
      'tpl_bold_pop': ('HECH MARATHI AAHE', 'NAKKI PAHA HE HOOK'),
      'tpl_pill_cinema': ('स्पष्ट आणि सुंदर मथळे', 'ब्राइट व्हिडिओवर स्पष्ट'),
      'tpl_hindi_indic': ('मराठी देवनागरी प्रो', 'स्वच्छ आणि स्पष्ट अक्षरे'),
      'tpl_street_vlog': ('Marathi vlog ekdam kadak', 'pratyek shabda sphasht'),
      'tpl_minimal_classic': ('सिनेमा स्टाईल सबटायटल्स', 'खाली सुंदर मांडणी'),
    },
    'gu': {
      'tpl_active_word': ('દરેક શબ્દ ચમકશે', 'બીટ સાથે લાઇવ પૉપ'),
      'tpl_bold_pop': ('AA GUJARATI CHHE', 'ABHI REEL HOOK BANAO'),
      'tpl_pill_cinema': ('સ્પષ્ટ ગુજરાતી કૅપ્શન', 'દરેક ફ્રેમ પર ક્લીન'),
      'tpl_hindi_indic': ('ગુજરાતી • હિન્દી પ્રો', 'સ્પષ્ટ અને સુંદર ટેક્સ્ટ'),
      'tpl_street_vlog': ('Gujarati vlog mast chhe', 'fast cut par sharp text'),
      'tpl_minimal_classic': ('સિનેમા સબટાઇટલ્સ', 'નીચે ક્લાસિક લુક'),
    },
    'pa': {
      'tpl_active_word': ('ਹਰ ਲਫ਼ਜ਼ ਚਮਕੇਗਾ', 'ਬੀਟ ਨਾਲ ਲਾਈਵ ਪੌਪ'),
      'tpl_bold_pop': ('EH PUNJABI VIBE HAI', 'REEL HOOK DEKHO VEERE'),
      'tpl_pill_cinema': ('ਸਾਫ਼ ਪੰਜਾਬੀ ਕੈਪਸ਼ਨ', 'ਹਰ ਫ਼ਰੇਮ ਤੇ ਸਪਸ਼ਟ'),
      'tpl_hindi_indic': ('ਪੰਜਾਬੀ ਗੁਰਮੁਖੀ ਪ੍ਰੋ', 'ਸੋਹਣੇ ਤੇ ਸਾਫ਼ ਅੱਖਰ'),
      'tpl_street_vlog': ('Punjabi vlog full kaim', 'har cut te sharp text'),
      'tpl_minimal_classic': ('ਸਿਨੇਮਾ ਸਬਟਾਈਟਲ', 'ਹੇਠਾਂ ਕਲਾਸਿਕ ਲੁੱਕ'),
    },
    'ta': {
      'tpl_active_word': ('ஒவ்வொரு சொல்லும் துல்லியம்', 'பீட் உடன் லைவ் பாப்'),
      'tpl_bold_pop': ('IDHU TAMIL STYLE DA', 'IPPO REEL PAARUNGA'),
      'tpl_pill_cinema': ('தெளிவான தமிழ் வசனம்', 'எந்த வீடியோவிலும் பளிச்'),
      'tpl_hindi_indic': ('தமிழ் • ஹிந்தி ப்ரோ', 'துல்லியமான எழுத்து நடை'),
      'tpl_street_vlog': (
        'Semma Tamil vlog captions',
        'fast cut la super look',
      ),
      'tpl_minimal_classic': ('சினிமா வசன நடை', 'கீழே நேர்த்தியான உரை'),
    },
    'te': {
      'tpl_active_word': ('ప్రతి పదం స్పష్టంగా', 'బీట్‌తో లైవ్ పాప్'),
      'tpl_bold_pop': ('IDI TELUGU VIBE RA', 'REEL HOOK CHUDANDI'),
      'tpl_pill_cinema': (
        'క్లీన్ తెలుగు క్యాప్షన్స్',
        'ప్రతి ఫ్రేమ్‌లో క్లియర్',
      ),
      'tpl_hindi_indic': ('తెలుగు • హిందీ ప్రో', 'అందమైన అక్షర శైలి'),
      'tpl_street_vlog': ('Super Telugu reel flow', 'fast cuts lo crisp text'),
      'tpl_minimal_classic': ('సినిమా సబ్‌టైటిల్స్', 'కింద క్లాసిక్ స్టైల్'),
    },
    'bn': {
      'tpl_active_word': ('প্রতিটি শব্দ স্পষ্ট', 'বিটের সাথে লাইভ পপ'),
      'tpl_bold_pop': ('ETA BANGLA HOOK', 'EKHONI DEKHO VIDEO'),
      'tpl_pill_cinema': ('পরিষ্কার বাংলা ক্যাপশন', 'উজ্জ্বল ফ্রেমেও স্পষ্ট'),
      'tpl_hindi_indic': ('বাংলা • হিন্দি প্রো', 'ঝকঝকে বাংলা ফন্ট'),
      'tpl_street_vlog': ('Darun Bangla vlog vibe', 'fast cut e sharp text'),
      'tpl_minimal_classic': ('সিনেমা সাবটাইটেল', 'নিচে মার্জিত লেখা'),
    },
    'es': {
      'tpl_active_word': ('Cada palabra destaca', 'al ritmo del beat'),
      'tpl_bold_pop': ('MIRA ESTE HOOK', 'NO DEJES DE VER'),
      'tpl_pill_cinema': ('Subtítulos claros aquí', 'legibles en cada toma'),
      'tpl_hindi_indic': ('Estilos globales pro', 'tipografía limpia y viva'),
      'tpl_street_vlog': ('Luces de ciudad', 'ritmo rápido de vlog'),
      'tpl_minimal_classic': ('Subtítulos de cine', 'limpios abajo del cuadro'),
    },
    'fr': {
      'tpl_active_word': ('Chaque mot ressort', 'synchronisé au rythme'),
      'tpl_bold_pop': ('STOP REGARDE ÇA', 'ACCROCHE QUI CLAQUE'),
      'tpl_pill_cinema': ('Cartes nettes et lisibles', 'sur toute image vive'),
      'tpl_hindi_indic': ('Styles studio multilingues', 'rendu net et précis'),
      'tpl_street_vlog': ('Rythme vlog urbain', 'coupes rapides et glow'),
      'tpl_minimal_classic': (
        'Sous-titres cinéma',
        'alignés proprement en bas',
      ),
    },
    'de': {
      'tpl_active_word': ('Jedes Wort sitzt', 'genau auf dem Beat'),
      'tpl_bold_pop': ('JETZT ANSEHEN', 'STARKER REEL HOOK'),
      'tpl_pill_cinema': ('Klare Kontrast-Karten', 'scharf auf jedem Video'),
      'tpl_hindi_indic': ('Studio Untertitel Pro', 'saubere Schriftführung'),
      'tpl_street_vlog': ('Schneller Vlog Flow', 'lebendiges Highlight'),
      'tpl_minimal_classic': ('Kino Untertitel Stil', 'dezent unten platziert'),
    },
    'pt': {
      'tpl_active_word': ('Cada palavra brilha', 'no ritmo da batida'),
      'tpl_bold_pop': ('PARE E VEJA ISSO', 'GANCHO QUE PRENDE'),
      'tpl_pill_cinema': ('Cards limpos e nítidos', 'leitura fácil no vídeo'),
      'tpl_hindi_indic': ('Estilos globais pro', 'fonte limpa e moderna'),
      'tpl_street_vlog': ('Luzes da cidade', 'cortes rápidos de vlog'),
      'tpl_minimal_classic': ('Legendas de cinema', 'elegantes na base'),
    },
    'id': {
      'tpl_active_word': ('Setiap kata menonjol', 'pas sesuai ketukan'),
      'tpl_bold_pop': ('TONTON HOOK INI', 'BIKIN BETAH NONTON'),
      'tpl_pill_cinema': ('Kartu teks jelas', 'mudah dibaca di layar'),
      'tpl_hindi_indic': ('Gaya Studio Pro', 'teks tajam dan rapi'),
      'tpl_street_vlog': ('Vibe vlog malam', 'potongan cepat estetik'),
      'tpl_minimal_classic': ('Subtitel gaya film', 'rapi di bagian bawah'),
    },
    'ar': {
      'tpl_active_word': ('كل كلمة واضحة', 'متزامنة مع الإيقاع'),
      'tpl_bold_pop': ('HADA ARABI STYLE', 'شاهد الآن فوراً'),
      'tpl_pill_cinema': ('ترجمة احترافية واضحة', 'تباين ممتاز للقراءة'),
      'tpl_hindi_indic': ('عربي وهندي وإنجليزي', 'خط واضح ومرتب'),
      'tpl_street_vlog': ('أسلوب فلوق سريع', 'إضاءة وحركة حية'),
      'tpl_minimal_classic': ('ترجمة سينمائية هادئة', 'مظهر نظيف بالأسفل'),
    },
    'ja': {
      'tpl_active_word': ('一語ずつポップ', 'ビートにぴったり同期'),
      'tpl_bold_pop': ('KORE MITEYO IMA', '今すぐチェックして'),
      'tpl_pill_cinema': ('読みやすい字幕カード', '明るい映像でも鮮明'),
      'tpl_hindi_indic': ('日本語・多言語プロ', '美しいフォント設計'),
      'tpl_street_vlog': ('Tokai vlog sutairu', '都会の速いカットに'),
      'tpl_minimal_classic': ('映画風シンプル字幕', '画面下に上品に配置'),
    },
    'ko': {
      'tpl_active_word': ('모든 단어가 살아남', '비트에 맞춰 팝업'),
      'tpl_bold_pop': ('JIGEUM BWABWAYO', '시선 집중 리얼 훅'),
      'tpl_pill_cinema': ('선명한 카드 자막', '밝은 배경에도 뚜렷함'),
      'tpl_hindi_indic': ('한국어 다국어 프로', '깔끔한 스튜디오 폰트'),
      'tpl_street_vlog': ('Seoul night vlog', '빠른 컷에 딱 맞게'),
      'tpl_minimal_classic': ('시네마 미니멀 자막', '하단에 단정하게 배치'),
    },
  };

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
