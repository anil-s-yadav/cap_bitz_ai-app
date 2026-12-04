import 'dart:io';

import 'package:cap_bitz/core/utils/cue_segmenter.dart';
import 'package:cap_bitz/data/datasources/app_preferences.dart';
import 'package:cap_bitz/data/datasources/caption_templates_catalog.dart';
import 'package:cap_bitz/data/datasources/device_storage_service.dart';
import 'package:cap_bitz/data/datasources/whisper_model_catalog.dart';
import 'package:cap_bitz/data/repositories/local_model_repository.dart';
import 'package:cap_bitz/domain/entities/ai_model_info.dart';
import 'package:cap_bitz/domain/entities/caption_style_config.dart';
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
    test('defines templates with audio assets and aligned word cues', () {
      final templates = CaptionTemplatesCatalog.all;
      expect(templates.length, equals(6));
      for (final tpl in templates) {
        expect(tpl.audioAssetPath, startsWith('assets/audio/'));
        expect(tpl.audioAssetPath, endsWith('.wav'));
        expect(tpl.sampleCues, isNotEmpty);
        for (final cue in tpl.sampleCues) {
          expect(cue.words, isNotEmpty);
          expect(cue.endMs, greaterThan(cue.startMs));
        }
      }
    });
  });
}
