import 'dart:convert';
import 'dart:io';

import 'package:cap_bitz/core/constants/app_constants.dart';
import 'package:cap_bitz/core/constants/token_cost_policy.dart';
import 'package:cap_bitz/core/constants/whisper_languages.dart';
import 'package:cap_bitz/core/utils/cue_segmenter.dart';
import 'package:cap_bitz/data/datasources/app_platform_service.dart';
import 'package:cap_bitz/data/datasources/app_preferences.dart';
import 'package:cap_bitz/data/datasources/caption_templates_catalog.dart';
import 'package:cap_bitz/data/datasources/device_storage_service.dart';
import 'package:cap_bitz/data/datasources/media_probe_service.dart';
import 'package:cap_bitz/data/datasources/whisper_model_catalog.dart';
import 'package:cap_bitz/data/repositories/cloud_transcription_repository.dart';
import 'package:cap_bitz/data/repositories/local_model_repository.dart';
import 'package:cap_bitz/data/repositories/local_transcription_repository.dart';
import 'package:cap_bitz/domain/entities/ai_model_info.dart';
import 'package:cap_bitz/domain/entities/caption_cue.dart';
import 'package:cap_bitz/domain/entities/caption_style_config.dart';
import 'package:cap_bitz/domain/entities/media_video_item.dart';
import 'package:cap_bitz/domain/entities/whisper_language.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

class _FakeStorageService extends DeviceStorageService {
  _FakeStorageService({required this.rootDir, this.availableBytes});

  final Directory rootDir;
  final int? availableBytes;

  @override
  Future<int?> getAvailableStorageBytes() async => availableBytes;

  @override
  Future<Directory> getModelsDirectory() async {
    final dir = Directory(p.join(rootDir.path, 'models'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  @override
  Future<Directory> getWorkTempDirectory() async {
    final dir = Directory(p.join(rootDir.path, 'work'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }
}

void main() {
  group('WhisperModelCatalog', () {
    test('defines verified HuggingFace GGML URLs for all 4 model tiers', () {
      for (final id in [
        'tiny-q5_0',
        'base-q5_0',
        'small-q5_0',
        'medium-q5_0',
      ]) {
        final spec = WhisperModelCatalog.byId(id);
        expect(spec, isNotNull);
        expect(
          spec!.downloadUrl,
          startsWith(
            'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/',
          ),
        );
        expect(spec.filename, endsWith('.bin'));
        expect(spec.minValidBytes, greaterThan(20 * 1024 * 1024));
      }
    });
  });

  group('CueSegmenter', () {
    test(
      'chunks speech segments into short-form 1-3 word Reels cues and strips noise tags',
      () {
        const segments = [
          WhisperTranscribeSegment(
            fromTs: Duration.zero,
            toTs: Duration(milliseconds: 900),
            text: '[BLANK_AUDIO]',
          ),
          WhisperTranscribeSegment(
            fromTs: Duration(milliseconds: 1000),
            toTs: Duration(milliseconds: 4000),
            text: 'बारिश में बिजली के तार से दूर रहें',
          ),
        ];

        final cues = CueSegmenter.fromWhisperSegments(
          segments: segments,
          density: CaptionDensity.shortFormReels,
          totalDurationMs: 5000,
        );

        expect(cues.length, greaterThanOrEqualTo(3));
        expect(cues.any((c) => c.text.contains('BLANK_AUDIO')), isFalse);
        for (var i = 0; i < cues.length; i++) {
          expect(cues[i].endMs, greaterThan(cues[i].startMs));
          expect(cues[i].words, isNotEmpty);
          if (i > 0) {
            expect(cues[i].startMs, greaterThanOrEqualTo(cues[i - 1].endMs));
          }
        }
      },
    );

    test('keeps longer phrase lines under standardSubtitles density', () {
      const segments = [
        WhisperTranscribeSegment(
          fromTs: Duration(milliseconds: 500),
          toTs: Duration(milliseconds: 3500),
          text: 'Welcome back everyone to another studio captioning tutorial',
        ),
      ];

      final cues = CueSegmenter.fromWhisperSegments(
        segments: segments,
        density: CaptionDensity.standardSubtitles,
        totalDurationMs: 4000,
      );

      expect(cues.length, lessThanOrEqualTo(2));
      expect(cues.first.words.length, greaterThan(3));
    });
  });

  group('LocalModelRepository', () {
    late Directory tempRoot;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tempRoot = await Directory.systemTemp.createTemp('capbitz_model_test_');
    });

    tearDown(() async {
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    test(
      'reports failed status when device storage is below requirement',
      () async {
        final prefs = await AppPreferences.create();
        final storage = _FakeStorageService(
          rootDir: tempRoot,
          availableBytes: 5 * 1024 * 1024, // Only 5 MB free
        );
        final repo = LocalModelRepository(
          prefs: prefs,
          storageService: storage,
        );

        final snapshots = await repo.downloadModel('base-q5_0').toList();
        expect(snapshots, isNotEmpty);
        expect(snapshots.last.status, equals(AiModelDownloadStatus.failed));
        expect(
          snapshots.last.errorMessage,
          contains('Not enough free storage'),
        );
      },
    );

    test(
      'treats small corrupt file as not downloaded until valid size exists',
      () async {
        final prefs = await AppPreferences.create();
        final storage = _FakeStorageService(
          rootDir: tempRoot,
          availableBytes: 5 * 1024 * 1024 * 1024,
        );
        final modelsDir = await storage.getModelsDirectory();
        final corruptFile = File(p.join(modelsDir.path, 'ggml-tiny-q5_1.bin'));
        await corruptFile.writeAsBytes([1, 2, 3, 4]);

        final repo = LocalModelRepository(
          prefs: prefs,
          storageService: storage,
        );
        final models = await repo.getModels();
        final tiny = models.firstWhere((m) => m.id == 'tiny-q5_0');
        expect(tiny.isDownloaded, isFalse);
        expect(await repo.getActiveModelId(), isNull);
      },
    );
  });

  group('CaptionTemplatesCatalog', () {
    test('defines templates with M4A audio assets and aligned word cues', () {
      expect(CaptionTemplatesCatalog.beatSfxAssetPath, endsWith('.m4a'));
      final templates = CaptionTemplatesCatalog.all;
      expect(templates.length, equals(6));
      for (final tpl in templates) {
        expect(tpl.audioAssetPath, startsWith('assets/audio/'));
        expect(tpl.audioAssetPath, endsWith('.m4a'));
        expect(tpl.sampleCues, isNotEmpty);
        for (final cue in tpl.sampleCues) {
          expect(cue.words, isNotEmpty);
          expect(cue.endMs, greaterThan(cue.startMs));
        }
      }
    });

    test(
      'personalizes template order and Native + Romanized sample previews',
      () {
        final hiOrdered = CaptionTemplatesCatalog.forLanguage('hi');
        expect(hiOrdered.first.id, 'tpl_hindi_indic');

        final hinglishOrdered = CaptionTemplatesCatalog.forLanguage('hinglish');
        expect(hinglishOrdered.first.id, 'tpl_active_word');

        final hiCue = CaptionTemplatesCatalog.localizedPreviewCue(
          hiOrdered.first,
          'hi',
        );
        expect(RegExp(r'[\u0900-\u097F]').hasMatch(hiCue.text), isTrue);

        final hiRomanHook = CaptionTemplatesCatalog.localizedPreviewCue(
          CaptionTemplatesCatalog.all.firstWhere((t) => t.id == 'tpl_bold_pop'),
          'hi',
        );
        expect(hiRomanHook.text, 'YE HINDI HAI DEKHO');

        final mrRomanHook = CaptionTemplatesCatalog.localizedPreviewCue(
          CaptionTemplatesCatalog.all.firstWhere((t) => t.id == 'tpl_bold_pop'),
          'mr',
        );
        expect(mrRomanHook.text, 'HECH MARATHI AAHE');

        final guRomanHook = CaptionTemplatesCatalog.localizedPreviewCue(
          CaptionTemplatesCatalog.all.firstWhere((t) => t.id == 'tpl_bold_pop'),
          'gu',
        );
        expect(guRomanHook.text, 'AA GUJARATI CHHE');

        final hinglishCue = CaptionTemplatesCatalog.localizedPreviewCue(
          hinglishOrdered.first,
          'hinglish',
        );
        expect(hinglishCue.text, 'Har word pop karega');

        expect(
          CaptionTemplatesCatalog.supportsLocalizedLoop('hinglish'),
          isTrue,
        );
        expect(CaptionTemplatesCatalog.supportsLocalizedLoop('en'), isFalse);
        final loopCues = CaptionTemplatesCatalog.localizedLoopCues(
          hinglishOrdered.first,
          'hinglish',
        );
        expect(loopCues.length, 2);
        expect(loopCues.first.text, 'Har word pop karega');
        expect(
          loopCues.last.endMs,
          equals(CaptionTemplatesCatalog.beatSfxDurationMs),
        );
      },
    );
  });

  group('LocalTranscriptionRepository language safeguards', () {
    test(
      'normalizes regional language codes and Hinglish to valid whisper.cpp codes',
      () {
        expect(
          LocalTranscriptionRepository.normalizeWhisperLanguageCode('hi'),
          equals('hi'),
        );
        expect(
          LocalTranscriptionRepository.normalizeWhisperLanguageCode('hinglish'),
          equals('hi'),
        );
        expect(
          WhisperLanguages.pinned.any((l) => l.code == 'hinglish'),
          isTrue,
        );
        expect(
          LocalTranscriptionRepository.normalizeWhisperLanguageCode('zh-TW'),
          equals('zh'),
        );
        expect(
          LocalTranscriptionRepository.normalizeWhisperLanguageCode('ht-HT'),
          equals('ht'),
        );
        expect(
          LocalTranscriptionRepository.normalizeWhisperLanguageCode('kk-KZ'),
          equals('kk'),
        );
        expect(
          LocalTranscriptionRepository.normalizeWhisperLanguageCode('mo'),
          equals('ro'),
        );
        expect(
          LocalTranscriptionRepository.normalizeWhisperLanguageCode('ia'),
          equals('auto'),
        );
        expect(
          LocalTranscriptionRepository.normalizeWhisperLanguageCode('ga'),
          equals('auto'),
        );
        expect(
          LocalTranscriptionRepository.normalizeWhisperLanguageCode(''),
          equals('auto'),
        );
      },
    );

    test(
      'uses compact non-zero maxContext across English, Auto, and Hindi',
      () {
        for (final lang in ['en', 'auto', 'es', 'fr', 'hi', 'ta']) {
          expect(
            LocalTranscriptionRepository.effectiveMaxContextFor(lang),
            greaterThan(0),
          );
        }
      },
    );

    test(
      'provides pure Devanagari anchor prompt for Hindi to prevent Urdu script drift',
      () {
        final hiPrompt = LocalTranscriptionRepository.scriptAnchorPromptFor(
          'hi',
        );
        expect(hiPrompt, isNotNull);
        expect(hiPrompt!, contains('हिंदी'));
        expect(RegExp(r'[\u0600-\u06FF]').hasMatch(hiPrompt), isFalse);

        expect(
          LocalTranscriptionRepository.scriptAnchorPromptFor('hinglish'),
          contains('Hinglish'),
        );
        expect(
          LocalTranscriptionRepository.scriptAnchorPromptFor('ta'),
          contains('தமிழ்'),
        );
        expect(
          LocalTranscriptionRepository.scriptAnchorPromptFor('en'),
          isNull,
        );
      },
    );

    test(
      'caps native CPU worker threads cleanly for heterogeneous mobile SoCs',
      () {
        expect(LocalTranscriptionRepository.recommendedThreadCount(2), 2);
        expect(LocalTranscriptionRepository.recommendedThreadCount(4), 2);
        expect(LocalTranscriptionRepository.recommendedThreadCount(6), 3);
        expect(LocalTranscriptionRepository.recommendedThreadCount(8), 4);
        expect(LocalTranscriptionRepository.recommendedThreadCount(12), 4);
      },
    );
  });

  group('TokenCostPolicy', () {
    test('calculates tiered duration token costs accurately', () {
      expect(TokenCostPolicy.tokensForDurationMs(0), 5);
      expect(TokenCostPolicy.tokensForDurationMs(9 * 60 * 1000 + 59000), 5);
      expect(TokenCostPolicy.tokensForDurationMs(10 * 60 * 1000), 10);
      expect(TokenCostPolicy.tokensForDurationMs(30 * 60 * 1000), 10);
      expect(TokenCostPolicy.tokensForDurationMs(30 * 60 * 1000 + 1), 20);
      expect(TokenCostPolicy.tokensForDurationMs(60 * 60 * 1000), 20);
      expect(TokenCostPolicy.tokensForDurationMs(60 * 60 * 1000 + 1), 35);
      expect(TokenCostPolicy.tokensForDurationMs(120 * 60 * 1000), 35);
    });

    test('exposes human-readable labels for all pricing tiers', () {
      expect(TokenCostPolicy.tiers.length, 4);
      expect(TokenCostPolicy.bucketLabelForDurationMs(45000), 'Under 10 mins');
      expect(
        TokenCostPolicy.bucketLabelForDurationMs(20 * 60 * 1000),
        '10 – 30 mins',
      );
      expect(
        TokenCostPolicy.bucketLabelForDurationMs(45 * 60 * 1000),
        '30 mins – 1 hour',
      );
      expect(
        TokenCostPolicy.bucketLabelForDurationMs(75 * 60 * 1000),
        'Over 1 hour',
      );
    });
  });

  group('AppPlatformService', () {
    const channel = MethodChannel('com.otterbitz.capbitz/app_services');

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test(
      'parses Play In-App Update states and launches store/legal URLs',
      () async {
        TestWidgetsFlutterBinding.ensureInitialized();
        final invokedCalls = <String>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              invokedCalls.add(call.method);
              return switch (call.method) {
                'getAppInfo' => {
                  'packageName': AppConstants.androidPackageId,
                  'versionName': '1.2.0',
                  'versionCode': 12,
                },
                'checkForAppUpdate' => {
                  'status': 'ok',
                  'updateAvailability': 2,
                  'immediateAllowed': true,
                  'flexibleAllowed': true,
                  'availableVersionCode': 15,
                  'installStatus': 0,
                  'clientVersionStalenessDays': 4,
                  'updatePriority': 3,
                },
                'startFlexibleUpdate' => 'downloaded',
                'completeFlexibleUpdate' => true,
                'openExternalUrl' => true,
                'openPlayStoreListing' => true,
                _ => null,
              };
            });

        final service = AppPlatformService();
        addTearDown(service.dispose);

        final info = await service.getAppInfo();
        expect(info.displayVersion, 'v1.2.0');
        expect(info.versionCode, 12);

        final check = await service.checkForAppUpdate();
        expect(check.hasUpdate, isTrue);
        expect(check.flexibleAllowed, isTrue);
        expect(check.availableVersionCode, 15);

        final dl = await service.startFlexibleUpdate();
        expect(dl, 'downloaded');
        expect(service.updateReadyToInstall.value, isTrue);

        final completed = await service.completeFlexibleUpdate();
        expect(completed, isTrue);
        expect(service.updateReadyToInstall.value, isFalse);

        expect(
          await service.openExternalUrl(AppConstants.privacyPolicyUrl),
          isTrue,
        );
        expect(await service.openPlayStoreListing(), isTrue);
        expect(
          invokedCalls,
          containsAll([
            'getAppInfo',
            'checkForAppUpdate',
            'startFlexibleUpdate',
            'completeFlexibleUpdate',
            'openExternalUrl',
            'openPlayStoreListing',
          ]),
        );
      },
    );
  });

  group('Phase 1 Cloud ASR & Precision Word Timing', () {
    late Directory tempRoot;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('capbitz_cloud_test_');
    });

    tearDown(() async {
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    test(
      'CueSegmenter.fromTimedWords splits on pauses and keeps acoustic timings',
      () {
        const words = [
          TimedTranscriptWord(word: 'Namaste', startMs: 100, endMs: 420),
          TimedTranscriptWord(word: 'dosto!', startMs: 440, endMs: 820),
          TimedTranscriptWord(word: 'Aaj', startMs: 1600, endMs: 1850),
          TimedTranscriptWord(word: 'hum', startMs: 1880, endMs: 2100),
          TimedTranscriptWord(word: 'seekhenge', startMs: 2120, endMs: 2650),
          TimedTranscriptWord(word: 'captions', startMs: 2680, endMs: 3200),
        ];

        final cues = CueSegmenter.fromTimedWords(
          words: words,
          density: CaptionDensity.shortFormReels,
          totalDurationMs: 4000,
        );

        expect(cues.length, 3);
        expect(cues[0].text, 'Namaste dosto!');
        expect(cues[0].words.first.startMs, 100);
        expect(cues[0].words.last.endMs, 820);
        expect(cues[1].text, 'Aaj hum seekhenge');
        expect(cues[1].startMs, 1600);
        expect(cues[2].text, 'captions');
      },
    );

    test(
      'parses Gemini word_info offsets and preserves spans during polish',
      () {
        final rawGemini = {
          'steps': [
            {
              'content': [
                {
                  'type': 'text',
                  'text': 'Cap Bitz studio',
                  'annotations': [
                    {
                      'type': 'word_info',
                      'text': 'Cap',
                      'start_offset': '0.120s',
                      'end_offset': '0.410s',
                    },
                    {
                      'type': 'word_info',
                      'text': 'Bitz',
                      'start_offset': '0.420s',
                      'end_offset': '0.780s',
                    },
                    {
                      'type': 'word_info',
                      'text': 'studio',
                      'start_offset': '0.820s',
                      'end_offset': '1.350s',
                    },
                  ],
                },
              ],
            },
          ],
        };

        final pass1 = CloudTranscriptionRepository.parseGeminiWordInfoList(
          rawGemini,
          3000,
        );
        expect(pass1.length, 3);
        expect(pass1[0].startMs, 120);
        expect(pass1[1].endMs, 780);

        final polished = CloudTranscriptionRepository.applyRefinedSpans(pass1, [
          {'startIdx': 0, 'endIdx': 1, 'text': 'CapBitz'},
          {'startIdx': 2, 'endIdx': 2, 'text': 'Studio AI'},
        ]);
        expect(polished.map((w) => w.word).toList(), [
          'CapBitz',
          'Studio',
          'AI',
        ]);
        expect(polished.first.startMs, 120);
        expect(polished.first.endMs, 780);
        expect(polished[1].startMs, 820);
        expect(polished[2].endMs, 1350);
      },
    );

    test(
      'CloudTranscriptionRepository blocks offline usage and supports chunked cloud transcription',
      () async {
        final fakeStorage = _FakeStorageService(rootDir: tempRoot);
        final videoFile = File(p.join(tempRoot.path, 'reel.mp4'))
          ..writeAsBytesSync(const [1, 2, 3, 4]);
        final videoItem = MediaVideoItem(
          id: 'vid_1',
          title: 'Long Podcast',
          filePath: videoFile.path,
          durationMs: 14 * 60 * 1000, // 14 mins -> splits into 2 chunks
          width: 1080,
          height: 1920,
          sceneKind: MockSceneKind.techPodcast,
          suggestedLanguageCode: 'hinglish',
          hasAudioTrack: true,
        );

        final offlineRepo = CloudTranscriptionRepository(
          storageService: fakeStorage,
          mediaProbeService: _StubMediaProbeService(videoItem.durationMs),
          connectivityCheck: () async => false,
        );

        await expectLater(
          offlineRepo.runPipeline(
            video: videoItem,
            languageCode: 'hinglish',
            density: CaptionDensity.shortFormReels,
            modelId: 'cloud-gemini-3.5',
          ),
          emitsThrough(
            emitsError(
              isA<StateError>().having(
                (e) => e.message,
                'offline msg',
                contains('Internet connection required'),
              ),
            ),
          ),
        );

        var chunkCalls = 0;
        final onlineRepo = CloudTranscriptionRepository(
          storageService: fakeStorage,
          mediaProbeService: _StubMediaProbeService(videoItem.durationMs),
          connectivityCheck: () async => true,
          audioExtractor:
              ({
                required videoPath,
                required outputPath,
                required startMs,
                required durationMs,
                onProgress,
              }) async {
                onProgress?.call(1.0);
                final f = File(outputPath)
                  ..writeAsBytesSync(List<int>.filled(128, 7));
                return f;
              },
          callableInvoker:
              ({
                required audioBase64,
                required mimeType,
                required languageCode,
                required density,
                required durationMs,
              }) async {
                chunkCalls++;
                expect(base64Decode(audioBase64).length, 128);
                expect(mimeType, 'audio/m4a');
                expect(languageCode, 'hinglish');
                if (chunkCalls == 1) {
                  return {
                    'transcript': 'Namaste dosto',
                    'words': [
                      {'word': 'Namaste', 'startMs': 100, 'endMs': 450},
                      {'word': 'dosto', 'startMs': 470, 'endMs': 900},
                    ],
                  };
                }
                return {
                  'transcript': 'Part two',
                  'words': [
                    {'word': 'Part', 'startMs': 200, 'endMs': 500},
                    {'word': 'two', 'startMs': 520, 'endMs': 850},
                  ],
                };
              },
        );

        final updates = await onlineRepo
            .runPipeline(
              video: videoItem,
              languageCode: 'hinglish',
              density: CaptionDensity.shortFormReels,
              modelId: 'cloud-gemini-3.5',
            )
            .toList();

        expect(chunkCalls, 2);
        expect(updates.last.stage, ProcessingStage.completed);
        final cues = onlineRepo.getLastGeneratedCues();
        expect(cues.length, 2);
        expect(cues[0].text, 'Namaste dosto');
        expect(cues[1].text, 'Part two');
        // Second chunk (starts at 12 mins) has 720,000 ms offset applied cleanly.
        expect(cues[1].startMs, 12 * 60 * 1000 + 200);
      },
    );

    test(
      'CloudTranscriptionRepository.translateCues translates existing captions while keeping cue timestamps',
      () async {
        final fakeStorage = _FakeStorageService(rootDir: tempRoot);
        final repo = CloudTranscriptionRepository(
          storageService: fakeStorage,
          mediaProbeService: _StubMediaProbeService(5000),
          connectivityCheck: () async => true,
          translateInvoker:
              ({required cues, required targetLanguageCode}) async {
                expect(targetLanguageCode, 'en');
                expect(cues.length, 1);
                return {
                  'cues': [
                    {
                      'id': cues.first['id'],
                      'text': 'Hello friends welcome',
                      'startMs': cues.first['startMs'],
                      'endMs': cues.first['endMs'],
                    },
                  ],
                };
              },
        );

        final translated = await repo.translateCues(
          targetLanguageCode: 'en',
          cues: const [
            CaptionCue(
              id: 'c1',
              startMs: 250,
              endMs: 1800,
              text: 'नमस्ते दोस्तों स्वागत है',
              words: [
                WordTiming(word: 'नमस्ते', startMs: 250, endMs: 900),
                WordTiming(word: 'दोस्तों', startMs: 950, endMs: 1800),
              ],
            ),
          ],
        );

        expect(translated.length, 1);
        expect(translated.first.text, 'Hello friends welcome');
        expect(translated.first.startMs, 250);
        expect(translated.first.endMs, 1800);
        expect(translated.first.words.length, 3);
      },
    );
  });
}

class _StubMediaProbeService extends MediaProbeService {
  _StubMediaProbeService(this.durationMs)
    : super(_FakeStorageService(rootDir: Directory.systemTemp));

  final int durationMs;

  @override
  Future<MediaProbeResult> probeVideo(String videoPath) async {
    return MediaProbeResult(
      durationMs: durationMs,
      width: 1080,
      height: 1920,
      hasAudioTrack: true,
    );
  }
}
