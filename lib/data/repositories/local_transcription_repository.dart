import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:ffmpeg_kit_flutter_new_full/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/return_code.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:whisper_ggml/whisper_ggml.dart';

import '../../core/utils/cue_segmenter.dart';
import '../../domain/entities/caption_cue.dart';
import '../../domain/entities/caption_style_config.dart';
import '../../domain/entities/media_video_item.dart';
import '../../domain/entities/whisper_language.dart';
import '../../domain/repositories/transcription_repository.dart';
import '../datasources/device_storage_service.dart';
import '../datasources/media_probe_service.dart';
import '../datasources/whisper_model_catalog.dart';
import 'local_model_repository.dart';

/// AI transcription pipeline combining FFmpeg 16kHz PCM audio extraction
/// and Whisper GGML speech recognition with script-anchoring and timing guards.
class LocalTranscriptionRepository implements TranscriptionRepository {
  LocalTranscriptionRepository({
    required this._modelRepository,
    required this._storageService,
    required this._mediaProbeService,
  });

  final LocalModelRepository _modelRepository;
  final DeviceStorageService _storageService;
  final MediaProbeService _mediaProbeService;

  static Future<void>? _activeNativeJob;

  bool _cancelled = false;
  int? _activeFfmpegSessionId;
  List<CaptionCue> _lastGeneratedCues = const [];

  @override
  List<CaptionCue> getLastGeneratedCues() => _lastGeneratedCues;

  @override
  String? getLastDetectedLanguageCode() => null;

  @override
  Future<List<CaptionCue>> translateCues({
    required List<CaptionCue> cues,
    required String targetLanguageCode,
  }) async {
    throw UnsupportedError(
      'Internet connection is required to translate captions.',
    );
  }

  @override
  Future<void> cancelPipeline() async {
    _cancelled = true;
    final sessionId = _activeFfmpegSessionId;
    if (sessionId != null) {
      await FFmpegKit.cancel(sessionId);
      _activeFfmpegSessionId = null;
    }
  }

  @override
  Stream<ProcessingProgressUpdate> runPipeline({
    required MediaVideoItem video,
    required String languageCode,
    required CaptionDensity density,
    required String modelId,
  }) {
    _cancelled = false;
    _lastGeneratedCues = const [];
    final controller = StreamController<ProcessingProgressUpdate>();

    () async {
      File? wavFile;
      File? whisperConvertedWav;
      Timer? whisperPulseTimer;

      try {
        final videoFile = File(video.filePath);
        if (!await videoFile.exists()) {
          throw StateError('Source video file no longer exists on device.');
        }

        if (!video.hasAudioTrack) {
          throw StateError(
            'This video has no audio track to transcribe. Pick a video with spoken audio.',
          );
        }

        final modelPath = await _modelRepository.getModelFilePath(modelId);
        if (modelPath == null) {
          throw StateError(
            'Active speech model is not downloaded yet. Download a model in AI Models first.',
          );
        }

        controller.add(
          const ProcessingProgressUpdate(
            stage: ProcessingStage.extractingAudio,
            progress: 0.04,
            statusLine: 'Inspecting audio stream...',
          ),
        );

        final probe = await _mediaProbeService.probeVideo(video.filePath);
        if (!probe.hasAudioTrack) {
          throw StateError(
            'No audio track found in video. Select a clip with spoken audio.',
          );
        }

        if (_cancelled) {
          await controller.close();
          return;
        }

        final workDir = await _storageService.getWorkTempDirectory();
        await _cleanupStaleWorkFiles(workDir);

        final stamp = DateTime.now().millisecondsSinceEpoch;
        wavFile = File(p.join(workDir.path, 'audio_$stamp.wav'));
        whisperConvertedWav = File('${wavFile.path}.wav');

        final extractCompleter = Completer<int?>();
        final durationMs = probe.durationMs.clamp(500, 36000000);

        final session = await FFmpegKit.executeWithArgumentsAsync(
          [
            '-y',
            '-i',
            video.filePath,
            '-vn',
            '-acodec',
            'pcm_s16le',
            '-ar',
            '16000',
            '-ac',
            '1',
            wavFile.path,
          ],
          (completedSession) async {
            final rc = await completedSession.getReturnCode();
            if (!extractCompleter.isCompleted) {
              extractCompleter.complete(rc?.getValue());
            }
          },
          null,
          (stats) {
            if (_cancelled || controller.isClosed) return;
            final ratio = (stats.getTime() / durationMs).clamp(0.0, 1.0);
            controller.add(
              ProcessingProgressUpdate(
                stage: ProcessingStage.extractingAudio,
                progress: 0.06 + (ratio * 0.22),
                statusLine: 'Extracting 16kHz mono PCM audio...',
              ),
            );
          },
        );
        _activeFfmpegSessionId = session.getSessionId();

        final extractRc = await extractCompleter.future;
        _activeFfmpegSessionId = null;

        if (_cancelled) {
          await controller.close();
          return;
        }

        if (extractRc == null || !ReturnCode.isSuccess(ReturnCode(extractRc))) {
          throw StateError(
            'Could not extract audio track from video (code $extractRc).',
          );
        }

        if (!await wavFile.exists() || await wavFile.length() < 100) {
          throw StateError('Extracted audio is empty.');
        }

        final previousJob = _activeNativeJob;
        if (previousJob != null) {
          if (!_cancelled && !controller.isClosed) {
            controller.add(
              const ProcessingProgressUpdate(
                stage: ProcessingStage.transcribingLocally,
                progress: 0.29,
                statusLine: 'Waiting for previous AI job to release...',
              ),
            );
          }
          try {
            await previousJob;
          } catch (_) {
            // Prior job failure is already handled by its own pipeline call.
          }
        }

        if (_cancelled) {
          await controller.close();
          return;
        }

        controller.add(
          const ProcessingProgressUpdate(
            stage: ProcessingStage.transcribingLocally,
            progress: 0.30,
            statusLine: 'Loading AI speech model...',
          ),
        );

        final spec = WhisperModelCatalog.byId(modelId);
        final whisper = Whisper(model: spec?.whisperModel ?? WhisperModel.base);
        final threads = recommendedThreadCount(Platform.numberOfProcessors);
        final normalizedLang = normalizeWhisperLanguageCode(languageCode);
        final promptKey = languageCode.trim().toLowerCase() == 'hinglish'
            ? 'hinglish'
            : normalizedLang;
        final anchorPrompt = scriptAnchorPromptFor(promptKey);
        final maxContext = effectiveMaxContextFor(normalizedLang);

        debugPrint(
          '[CapBitzWhisper] start lang=$languageCode->$normalizedLang model=$modelId threads=$threads maxContext=$maxContext hasPrompt=${anchorPrompt != null} durationMs=$durationMs',
        );

        final startedAt = DateTime.now();
        var lastProgress = 0.30;
        var lastNativePercent = 0;

        // Smooth asymptotic heartbeat up to 94% so short (<30s) single-window
        // clips and ARM64 devices without native callback updates never stall
        // against a hard 85% wall while AI inference is actively decoding.
        whisperPulseTimer = Timer.periodic(const Duration(seconds: 1), (_) {
          if (_cancelled || controller.isClosed) return;
          final elapsedSec = DateTime.now().difference(startedAt).inSeconds;
          if (lastProgress < 0.94) {
            final step = ((0.94 - lastProgress) * 0.14).clamp(0.005, 0.035);
            lastProgress = (lastProgress + step).clamp(0.30, 0.94);
          }
          final status = lastNativePercent > 0
              ? 'Recognizing spoken words ($lastNativePercent%)...'
              : elapsedSec < 4
              ? 'Warming up AI speech model...'
              : 'Recognizing spoken words (${elapsedSec}s)...';
          controller.add(
            ProcessingProgressUpdate(
              stage: ProcessingStage.transcribingLocally,
              progress: lastProgress,
              statusLine: status,
            ),
          );
        });

        final timeoutSeconds = math.max(
          150,
          (durationMs / 1000).ceil() * 6 + 60,
        );
        final jobCompleter = Completer<void>();
        _activeNativeJob = jobCompleter.future;

        late final WhisperTranscribeResponse response;
        try {
          response = await whisper
              .transcribe(
                modelPath: modelPath,
                transcribeRequest: TranscribeRequest(
                  audio: wavFile.path,
                  language: normalizedLang,
                  isTranslate: false,
                  threads: threads,
                  isNoTimestamps: false,
                  // Avoid max_len=1 token chopping so multi-byte Indic UTF-8 glyphs
                  // and whole-phrase words decode cleanly before CueSegmenter chunks.
                  splitOnWord: false,
                  initialPrompt: anchorPrompt,
                  noContext: true,
                  // Keep a compact non-zero context budget across ALL languages
                  // (including English/Auto) because maxContext: 0 disables text
                  // conditioning and can stall whisper.cpp on temperature fallbacks.
                  maxContext: maxContext,
                  suppressNonSpeechTokens: true,
                ),
                onProgress: (percent) {
                  if (_cancelled || controller.isClosed || percent <= 0) return;
                  if (percent > lastNativePercent) {
                    lastNativePercent = percent;
                  }
                  final mapped =
                      0.30 + ((percent.clamp(0, 100) / 100.0) * 0.64);
                  if (mapped > lastProgress) {
                    lastProgress = mapped;
                    controller.add(
                      ProcessingProgressUpdate(
                        stage: ProcessingStage.transcribingLocally,
                        progress: mapped,
                        statusLine: 'Recognizing spoken words ($percent%)...',
                      ),
                    );
                  }
                },
              )
              .timeout(
                Duration(seconds: timeoutSeconds),
                onTimeout: () => throw StateError(
                  'AI speech recognition took longer than ${timeoutSeconds}s. Try Tiny or Base Q5 for faster transcription.',
                ),
              );
        } finally {
          if (!jobCompleter.isCompleted) {
            jobCompleter.complete();
          }
          if (identical(_activeNativeJob, jobCompleter.future)) {
            _activeNativeJob = null;
          }
        }

        whisperPulseTimer.cancel();
        whisperPulseTimer = null;

        debugPrint(
          '[CapBitzWhisper] done lang=$normalizedLang elapsedMs=${DateTime.now().difference(startedAt).inMilliseconds} segments=${response.segments?.length ?? 0}',
        );

        if (_cancelled) {
          await controller.close();
          return;
        }

        controller.add(
          const ProcessingProgressUpdate(
            stage: ProcessingStage.preparingCaptions,
            progress: 0.96,
            statusLine: 'Aligning timestamps & safe zones...',
          ),
        );

        final rawSegments =
            response.segments ?? const <WhisperTranscribeSegment>[];
        var cues = CueSegmenter.fromWhisperSegments(
          segments: rawSegments,
          density: density,
          totalDurationMs: probe.durationMs,
          idPrefix: 'cue_${DateTime.now().millisecondsSinceEpoch}',
        );

        if (cues.isEmpty && response.text.trim().isNotEmpty) {
          final fallbackEnd = probe.durationMs.clamp(800, 6000);
          final text = response.text.trim();
          cues = [
            CaptionCue(
              id: 'cue_${DateTime.now().millisecondsSinceEpoch}_1',
              startMs: 0,
              endMs: fallbackEnd,
              text: text,
              words: CaptionCue.estimateWordTimings(
                text: text,
                startMs: 0,
                endMs: fallbackEnd,
              ),
            ),
          ];
        }

        _lastGeneratedCues = cues;

        if (!controller.isClosed) {
          controller.add(
            const ProcessingProgressUpdate(
              stage: ProcessingStage.completed,
              progress: 1.0,
              statusLine: 'Captions ready!',
            ),
          );
        }
      } catch (e, st) {
        if (!_cancelled && !controller.isClosed) {
          controller.addError(e, st);
        }
      } finally {
        whisperPulseTimer?.cancel();
        await _safeDelete(wavFile);
        await _safeDelete(whisperConvertedWav);
        if (!controller.isClosed) {
          await controller.close();
        }
      }
    }();

    return controller.stream;
  }

  /// Compact rolling text context budget applied uniformly to all languages
  /// so non-script-anchored languages (e.g. English, Auto, Spanish) also avoid
  /// `maxContext: 0` temperature-fallback stalls.
  static const int defaultMaxContext = 64;

  static int effectiveMaxContextFor(String normalizedLanguageCode) =>
      defaultMaxContext;

  /// Caps ggml CPU workers to 2-4 threads so heterogeneous big.LITTLE mobile
  /// SoCs do not stall big performance cores on slow efficiency-core barriers.
  static int recommendedThreadCount(int processorCount) =>
      (processorCount / 2).round().clamp(2, 4);

  Future<void> _cleanupStaleWorkFiles(Directory workDir) async {
    try {
      if (!await workDir.exists()) return;
      final cutoff = DateTime.now().subtract(const Duration(minutes: 2));
      await for (final entity in workDir.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        if (!name.startsWith('audio_')) continue;
        final modified = await entity.lastModified();
        if (modified.isBefore(cutoff)) {
          await _safeDelete(entity);
        }
      }
    } catch (_) {
      // Best-effort temp cleanup.
    }
  }

  Future<void> _safeDelete(File? file) async {
    if (file == null) return;
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Ignore temp cleanup races.
    }
  }

  /// Maps regional UI codes to canonical codes recognized by `whisper_lang_id`.
  static String normalizeWhisperLanguageCode(String code) {
    final trimmed = code.trim();
    if (trimmed.isEmpty || trimmed == 'auto') return 'auto';
    return switch (trimmed.toLowerCase()) {
      'hinglish' => 'hi',
      'zh-tw' => 'zh',
      'ht-ht' => 'ht',
      'kk-kz' => 'kk',
      'mo' => 'ro',
      // whisper.cpp v1.9.5 g_lang table omits Interlingua ('ia') and Irish ('ga');
      // fall back safely to auto-detect instead of failing whisper_lang_id.
      'ia' || 'ga' => 'auto',
      _ => trimmed,
    };
  }

  /// Concise native-script anchor prompts keeping Hindi in Devanagari (instead
  /// of drifting to Urdu Perso-Arabic) without bloating token context.
  static String? scriptAnchorPromptFor(String normalizedLanguageCode) {
    return switch (normalizedLanguageCode) {
      'hinglish' =>
        'Namaste dosto, aaj ka video Hindi aur English Hinglish mein hai.',
      'hi' => 'नमस्ते, यह हिंदी वीडियो है।',
      'mr' => 'नमस्कार, हा मराठी व्हिडिओ आहे।',
      'ne' => 'नमस्ते, यो नेपाली भिडियो हो।',
      'sa' => 'नमस्ते, संस्कृत भाषा।',
      'ur' => 'السلام علیکم، اردو ویڈیو۔',
      'ta' => 'வணக்கம், தமிழ் காணொளி.',
      'te' => 'నమస్కారం, తెలుగు వీడియో.',
      'bn' => 'নমস্কার, বাংলা ভিডিও।',
      'gu' => 'નમસ્તે, ગુજરાતી વિડિયો.',
      'pa' => 'ਸਤ ਸ੍ਰੀ ਅਕਾਲ, ਪੰਜਾਬੀ।',
      'kn' => 'ನಮಸ್ಕಾರ, ಕನ್ನಡ ವೀಡಿಯೊ.',
      'ml' => 'നമസ്കാരം, മലയാളം.',
      'ar' => 'مرحبا، فيديو باللغة العربية.',
      'zh' => '你好，这是中文视频。',
      'ja' => 'こんにちは、日本語の動画です。',
      'ko' => '안녕하세요, 한국어 영상입니다.',
      _ => null,
    };
  }
}
