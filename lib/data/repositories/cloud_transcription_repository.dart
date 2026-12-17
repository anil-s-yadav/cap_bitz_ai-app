import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:cloud_functions/cloud_functions.dart';
import 'package:dio/dio.dart';
import 'package:ffmpeg_kit_flutter_new_full/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/return_code.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../core/constants/whisper_languages.dart';
import '../../core/utils/cue_segmenter.dart';
import '../../domain/entities/caption_cue.dart';
import '../../domain/entities/caption_style_config.dart';
import '../../domain/entities/media_video_item.dart';
import '../../domain/entities/whisper_language.dart';
import '../../domain/repositories/transcription_repository.dart';
import '../datasources/device_storage_service.dart';
import '../datasources/media_probe_service.dart';

/// Payload signature allowing Cloud Functions invocations to be swapped in tests.
typedef CloudTranscribeInvoker =
    Future<Map<String, dynamic>> Function({
      required String audioBase64,
      required String mimeType,
      required String languageCode,
      required String density,
      required int durationMs,
    });

/// Payload signature allowing Cloud caption translation to be swapped in tests.
typedef CloudTranslateInvoker =
    Future<Map<String, dynamic>> Function({
      required List<Map<String, dynamic>> cues,
      required String targetLanguageCode,
    });

/// Signature for extracting a speech-ready audio chunk from [videoPath].
typedef AudioChunkExtractor =
    Future<File> Function({
      required String videoPath,
      required String outputPath,
      required int startMs,
      required int durationMs,
      void Function(double ratio)? onProgress,
    });

/// Optional connectivity probe signature.
typedef NetworkReachabilityCheck = Future<bool> Function();

/// Cloud speech-to-text transcription repository aligned with Phase 4 Firebase
/// security: extracts compact 16kHz speech-filtered `.m4a` audio on device and
/// transcribes online via Firebase Cloud Functions (`transcribeAudio`) or a
/// local `--dart-define=CAPBITZ_GEMINI_API_KEY` developer key during Phase 1 testing.
class CloudTranscriptionRepository implements TranscriptionRepository {
  CloudTranscriptionRepository({
    required this._storageService,
    required this._mediaProbeService,
    this.callableInvoker,
    this.translateInvoker,
    this.audioExtractor,
    this.connectivityCheck,
    Dio? dio,
    String? devGeminiApiKey,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 25),
               receiveTimeout: const Duration(minutes: 4),
             ),
           ),
       _devGeminiApiKey =
           (devGeminiApiKey ??
                   const String.fromEnvironment('CAPBITZ_GEMINI_API_KEY'))
               .trim();

  final DeviceStorageService _storageService;
  final MediaProbeService _mediaProbeService;
  final CloudTranscribeInvoker? callableInvoker;
  final CloudTranslateInvoker? translateInvoker;
  final AudioChunkExtractor? audioExtractor;
  final NetworkReachabilityCheck? connectivityCheck;
  final Dio _dio;
  final String _devGeminiApiKey;

  static const int _chunkDurationMs =
      12 * 60 * 1000; // 12 min/chunk (~4.3 MB m4a)
  static const String _geminiInteractionsUrl =
      'https://generativelanguage.googleapis.com/v1beta/interactions';

  bool _cancelled = false;
  int? _activeFfmpegSessionId;
  CancelToken? _activeDioCancel;
  List<CaptionCue> _lastGeneratedCues = const [];
  String? _lastDetectedLanguageCode;

  @override
  List<CaptionCue> getLastGeneratedCues() => _lastGeneratedCues;

  @override
  String? getLastDetectedLanguageCode() => _lastDetectedLanguageCode;

  @override
  Future<void> cancelPipeline() async {
    _cancelled = true;
    _activeDioCancel?.cancel('Cancelled by user');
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
    _lastDetectedLanguageCode = null;
    final controller = StreamController<ProcessingProgressUpdate>();

    () async {
      final tempFiles = <File>[];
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

        controller.add(
          const ProcessingProgressUpdate(
            stage: ProcessingStage.extractingAudio,
            progress: 0.04,
            statusLine: 'Checking internet connection...',
          ),
        );

        final online = await _isOnline();
        if (!online) {
          throw StateError(
            'Internet connection required for Bitz AI captions.',
          );
        }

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

        final durationMs = math.max(500, probe.durationMs);
        final chunkRanges = _buildChunkRanges(durationMs);
        final allWords = <TimedTranscriptWord>[];
        final fallbackTranscripts = <String>[];
        final stamp = DateTime.now().millisecondsSinceEpoch;
        final jobId = 'job_${stamp}_$durationMs';

        for (var i = 0; i < chunkRanges.length; i++) {
          if (_cancelled) {
            await controller.close();
            return;
          }

          final range = chunkRanges[i];
          final chunkPath = p.join(workDir.path, 'cloud_audio_${stamp}_$i.m4a');
          final chunkFile = File(chunkPath);
          tempFiles.add(chunkFile);

          final chunkBaseProgress = i / chunkRanges.length;
          final chunkWeight = 1.0 / chunkRanges.length;

          controller.add(
            ProcessingProgressUpdate(
              stage: ProcessingStage.extractingAudio,
              progress: (0.06 + chunkBaseProgress * 0.24).clamp(0.06, 0.30),
              statusLine: chunkRanges.length > 1
                  ? 'Preparing speech audio (${i + 1}/${chunkRanges.length})...'
                  : 'Extracting clarity-enhanced audio...',
            ),
          );

          final extracted = audioExtractor != null
              ? await audioExtractor!(
                  videoPath: video.filePath,
                  outputPath: chunkPath,
                  startMs: range.startMs,
                  durationMs: range.durationMs,
                  onProgress: (ratio) {
                    if (_cancelled || controller.isClosed) return;
                    final overall =
                        0.06 + (chunkBaseProgress + ratio * chunkWeight) * 0.24;
                    controller.add(
                      ProcessingProgressUpdate(
                        stage: ProcessingStage.extractingAudio,
                        progress: overall.clamp(0.06, 0.30),
                        statusLine: 'Extracting speech audio...',
                      ),
                    );
                  },
                )
              : await _extractSpeechM4a(
                  videoPath: video.filePath,
                  outputPath: chunkPath,
                  startMs: range.startMs,
                  durationMs: range.durationMs,
                  onProgress: (ratio) {
                    if (_cancelled || controller.isClosed) return;
                    final overall =
                        0.06 + (chunkBaseProgress + ratio * chunkWeight) * 0.24;
                    controller.add(
                      ProcessingProgressUpdate(
                        stage: ProcessingStage.extractingAudio,
                        progress: overall.clamp(0.06, 0.30),
                        statusLine: 'Extracting speech audio...',
                      ),
                    );
                  },
                );

          if (_cancelled) {
            await controller.close();
            return;
          }

          if (!await extracted.exists() || await extracted.length() < 64) {
            throw StateError('Extracted speech audio chunk is empty.');
          }

          final uploadProgressStart = 0.32 + chunkBaseProgress * 0.58;
          controller.add(
            ProcessingProgressUpdate(
              stage: ProcessingStage.transcribingLocally,
              progress: uploadProgressStart.clamp(0.32, 0.90),
              statusLine: chunkRanges.length > 1
                  ? 'Transcribing with Bitz AI (${i + 1}/${chunkRanges.length})...'
                  : 'Running Bitz AI transcription...',
            ),
          );

          final audioBytes = await extracted.readAsBytes();
          final audioBase64 = base64Encode(audioBytes);
          final responseMap = await _invokeCloudAsr(
            audioBase64: audioBase64,
            mimeType: 'audio/m4a',
            languageCode: languageCode,
            density: density.name,
            durationMs: range.durationMs,
            jobId: jobId,
            chunkIndex: i,
            totalChunks: chunkRanges.length,
            totalDurationMs: durationMs,
          );
          final detected = (responseMap['detectedLanguage'] as String?)?.trim();
          if (detected != null && detected.isNotEmpty) {
            _lastDetectedLanguageCode ??= detected;
          }

          final parsed = parseCloudAsrResponse(
            responseMap: responseMap,
            chunkOffsetMs: range.startMs,
            maxChunkDurationMs: range.durationMs,
          );

          if (parsed.words.isNotEmpty) {
            allWords.addAll(parsed.words);
          } else if (parsed.transcript.isNotEmpty) {
            fallbackTranscripts.add(parsed.transcript);
          }
        }

        if (_cancelled) {
          await controller.close();
          return;
        }

        controller.add(
          const ProcessingProgressUpdate(
            stage: ProcessingStage.preparingCaptions,
            progress: 0.95,
            statusLine: 'Syncing word-level timing & safe zones...',
          ),
        );

        var cues = CueSegmenter.fromTimedWords(
          words: allWords,
          density: density,
          totalDurationMs: durationMs,
          idPrefix: 'cue_$stamp',
        );

        if (cues.isEmpty && fallbackTranscripts.isNotEmpty) {
          final mergedText = fallbackTranscripts.join(' ').trim();
          final segDur = durationMs.clamp(800, 12000);
          cues = [
            CaptionCue(
              id: 'cue_${stamp}_1',
              startMs: 0,
              endMs: segDur,
              text: mergedText,
              words: CaptionCue.estimateWordTimings(
                text: mergedText,
                startMs: 0,
                endMs: segDur,
              ),
            ),
          ];
        }

        if (cues.isEmpty) {
          throw StateError(
            'No recognizable speech was detected in this video.',
          );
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
        for (final file in tempFiles) {
          await _safeDelete(file);
        }
        if (!controller.isClosed) {
          await controller.close();
        }
      }
    }();

    return controller.stream;
  }

  Future<bool> _isOnline() async {
    if (connectivityCheck != null) {
      return connectivityCheck!();
    }
    if (callableInvoker != null) {
      return true;
    }
    try {
      final result = await InternetAddress.lookup(
        'generativelanguage.googleapis.com',
      ).timeout(const Duration(seconds: 4));
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> _invokeCloudAsr({
    required String audioBase64,
    required String mimeType,
    required String languageCode,
    required String density,
    required int durationMs,
    String? jobId,
    int chunkIndex = 0,
    int totalChunks = 1,
    int? totalDurationMs,
  }) async {
    if (callableInvoker != null) {
      return callableInvoker!(
        audioBase64: audioBase64,
        mimeType: mimeType,
        languageCode: languageCode,
        density: density,
        durationMs: durationMs,
      );
    }

    if (_devGeminiApiKey.isNotEmpty) {
      return _callDirectDevGeminiAsr(
        audioBase64: audioBase64,
        mimeType: mimeType,
        languageCode: languageCode,
        durationMs: durationMs,
      );
    }

    // Production / Phase-4 path: Ensure signed-in Google account + invoke
    // Firebase Cloud Function (`transcribeAudio`) protected by App Check.
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) {
      throw StateError('Please sign in with Google to use Bitz AI captions.');
    }

    final callable = FirebaseFunctions.instanceFor(region: 'us-central1')
        .httpsCallable(
          'transcribeAudio',
          options: HttpsCallableOptions(timeout: const Duration(minutes: 5)),
        );

    try {
      final res = await callable.call<Map<dynamic, dynamic>>({
        'audioBase64': audioBase64,
        'mimeType': mimeType,
        'languageCode': languageCode,
        'density': density,
        'durationMs': durationMs,
        'jobId': ?jobId,
        'chunkIndex': chunkIndex,
        'totalChunks': totalChunks,
        'totalDurationMs': ?totalDurationMs,
      });
      return Map<String, dynamic>.from(res.data);
    } on FirebaseFunctionsException catch (e) {
      debugPrint(
        '[CapBitzCloudASR] FirebaseFunctionsException ${e.code}: ${e.message}',
      );
      if (e.code == 'unauthenticated' || e.code == 'permission-denied') {
        throw StateError(
          'Google Sign-In required. Please sign in and try again.',
        );
      }
      if (e.code == 'not-found') {
        throw StateError(
          'Bitz AI backend is not deployed yet on capbitz-4c999. Deploy functions/ or run with --dart-define=CAPBITZ_GEMINI_API_KEY=... for local testing.',
        );
      }
      if (e.code == 'failed-precondition') {
        throw StateError(
          e.message ??
              'Add CLOUDFLARE_ACCOUNT_ID/CLOUDFLARE_API_TOKEN and/or CAPBITZ_GEMINI_API_KEY in functions/.env and deploy.',
        );
      }
      throw StateError(e.message ?? 'Cloud transcription failed (${e.code}).');
    }
  }

  Future<Map<String, dynamic>> _callDirectDevGeminiAsr({
    required String audioBase64,
    required String mimeType,
    required String languageCode,
    required int durationMs,
  }) async {
    _activeDioCancel?.cancel();
    _activeDioCancel = CancelToken();

    final norm = languageCode.trim().toLowerCase();
    final langHints = (norm == 'en' || norm == 'auto')
        ? const <String>[]
        : toGeminiBcp47Codes(languageCode);
    Response<dynamic> resp;
    try {
      resp = await _dio.post<dynamic>(
        _geminiInteractionsUrl,
        cancelToken: _activeDioCancel,
        options: Options(
          headers: {
            'Content-Type': 'application/json',
            'x-goog-api-key': _devGeminiApiKey,
          },
        ),
        data: {
          'model': 'models/gemini-3.5-transcribe',
          'input': [
            {'type': 'audio', 'data': audioBase64, 'mime_type': mimeType},
          ],
          'generation_config': {
            'transcription_config': {
              'language_codes': langHints,
              'mode': {
                'type': 'verbatim',
                'timestamp_granularities': ['word'],
              },
            },
          },
        },
      );
    } on DioException catch (e) {
      if (langHints.isNotEmpty && e.response?.statusCode == 400) {
        resp = await _dio.post<dynamic>(
          _geminiInteractionsUrl,
          cancelToken: _activeDioCancel,
          options: Options(
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': _devGeminiApiKey,
            },
          ),
          data: {
            'model': 'models/gemini-3.5-transcribe',
            'input': [
              {'type': 'audio', 'data': audioBase64, 'mime_type': mimeType},
            ],
            'generation_config': {
              'transcription_config': {
                'language_codes': <String>[],
                'mode': {
                  'type': 'verbatim',
                  'timestamp_granularities': ['word'],
                },
              },
            },
          },
        );
      } else {
        throw StateError(
          'Cloud ASR error (${e.response?.statusCode ?? 'network'}): ${e.message}',
        );
      }
    }

    final raw = resp.data is Map
        ? Map<String, dynamic>.from(resp.data as Map)
        : <String, dynamic>{};
    final pass1Words = parseGeminiWordInfoList(raw, durationMs);
    final rawText = extractGeminiOutputText(raw);

    if (pass1Words.isEmpty) {
      return {'transcript': rawText, 'words': const <Map<String, dynamic>>[]};
    }

    // Pass 2 contextual & cross-language translation/polish (text-only Gemini 3.5 Flash-Lite)
    // Legacy audio-grounded gemini-4-hydrogen preserved in comments for Phase 4 Ultra-Pro tier.
    if (pass1Words.isNotEmpty) {
      try {
        const batchSize = 350;
        final batched = <TimedTranscriptWord>[];
        var anyRefined = false;
        for (var offset = 0; offset < pass1Words.length; offset += batchSize) {
          final slice = pass1Words.sublist(
            offset,
            math.min(pass1Words.length, offset + batchSize),
          );
          final indexed = [
            for (var i = 0; i < slice.length; i++) '$i:${slice[i].word}',
          ].join(' ');
          final refineResp = await _dio.post<dynamic>(
            _geminiInteractionsUrl,
            cancelToken: _activeDioCancel,
            options: Options(
              headers: {
                'Content-Type': 'application/json',
                'x-goog-api-key': _devGeminiApiKey,
              },
              receiveTimeout: const Duration(seconds: 45),
            ),
            data: {
              'model': 'gemini-3.5-flash-lite',
              'input': _buildDevRefinementPrompt(languageCode, indexed),
              'response_format': {
                'type': 'text',
                'mime_type': 'application/json',
                'schema': {
                  'type': 'object',
                  'properties': {
                    'spans': {
                      'type': 'array',
                      'items': {
                        'type': 'object',
                        'properties': {
                          'startIdx': {'type': 'integer'},
                          'endIdx': {'type': 'integer'},
                          'text': {'type': 'string'},
                        },
                        'required': ['startIdx', 'endIdx', 'text'],
                      },
                    },
                  },
                  'required': ['spans'],
                },
              },
            },
          );
          final refineJson = extractGeminiOutputText(
            Map<String, dynamic>.from(refineResp.data as Map),
          );
          if (refineJson.isNotEmpty) {
            final decoded = jsonDecode(refineJson) as Map<String, dynamic>;
            final spans = decoded['spans'] as List<dynamic>?;
            if (spans != null && spans.isNotEmpty) {
              batched.addAll(applyRefinedSpans(slice, spans));
              anyRefined = true;
              continue;
            }
          }
          batched.addAll(slice);
        }
        if (anyRefined && batched.isNotEmpty) {
          return {
            'transcript': batched.map((w) => w.word).join(' '),
            'words': [
              for (final w in batched)
                {'word': w.word, 'startMs': w.startMs, 'endMs': w.endMs},
            ],
          };
        }
      } catch (_) {
        // Keep Pass-1 word-timed output if Pass-2 times out or fails.
      }
    }

    return {
      'transcript': rawText.isNotEmpty
          ? rawText
          : pass1Words.map((w) => w.word).join(' '),
      'words': [
        for (final w in pass1Words)
          {'word': w.word, 'startMs': w.startMs, 'endMs': w.endMs},
      ],
    };
  }

  Future<File> _extractSpeechM4a({
    required String videoPath,
    required String outputPath,
    required int startMs,
    required int durationMs,
    void Function(double ratio)? onProgress,
  }) async {
    final completer = Completer<int?>();
    final args = <String>[
      '-y',
      if (startMs > 0) ...['-ss', (startMs / 1000.0).toStringAsFixed(3)],
      '-i',
      videoPath,
      if (startMs > 0 || durationMs > 0) ...[
        '-t',
        (durationMs / 1000.0).toStringAsFixed(3),
      ],
      '-vn',
      // Speech-clarity pre-processing: remove sub-80Hz wind/traffic rumble and
      // gently normalize quiet voices so cloud ASR decodes crisp words.
      '-af',
      'highpass=f=80,dynaudnorm=f=150:g=15',
      '-c:a',
      'aac',
      '-b:a',
      '48k',
      '-ar',
      '16000',
      '-ac',
      '1',
      outputPath,
    ];

    final session = await FFmpegKit.executeWithArgumentsAsync(
      args,
      (completedSession) async {
        final rc = await completedSession.getReturnCode();
        if (!completer.isCompleted) {
          completer.complete(rc?.getValue());
        }
      },
      null,
      (stats) {
        if (onProgress == null || durationMs <= 0) return;
        onProgress((stats.getTime() / durationMs).clamp(0.0, 1.0));
      },
    );
    _activeFfmpegSessionId = session.getSessionId();

    final rc = await completer.future;
    _activeFfmpegSessionId = null;

    if (rc == null || !ReturnCode.isSuccess(ReturnCode(rc))) {
      throw StateError('Could not extract speech audio (FFmpeg code $rc).');
    }
    return File(outputPath);
  }

  static List<({int startMs, int durationMs})> _buildChunkRanges(
    int totalDurationMs,
  ) {
    if (totalDurationMs <= _chunkDurationMs) {
      return [(startMs: 0, durationMs: totalDurationMs)];
    }
    final ranges = <({int startMs, int durationMs})>[];
    var cursor = 0;
    while (cursor < totalDurationMs) {
      final remaining = totalDurationMs - cursor;
      final len = math.min(_chunkDurationMs, remaining);
      ranges.add((startMs: cursor, durationMs: len));
      cursor += len;
    }
    return ranges;
  }

  /// Parses either Firebase Cloud Function normalized `{ transcript, words }`
  /// payload or raw Gemini Interactions JSON into offset-adjusted timed words.
  @visibleForTesting
  static ({String transcript, List<TimedTranscriptWord> words})
  parseCloudAsrResponse({
    required Map<String, dynamic> responseMap,
    required int chunkOffsetMs,
    required int maxChunkDurationMs,
  }) {
    final transcript = (responseMap['transcript'] as String? ?? '').trim();
    final rawWords = responseMap['words'] as List<dynamic>?;
    final parsed = <TimedTranscriptWord>[];

    if (rawWords != null && rawWords.isNotEmpty) {
      int cursor = chunkOffsetMs;
      for (final entry in rawWords) {
        if (entry is! Map) continue;
        final token = (entry['word'] ?? entry['text'] ?? '').toString().trim();
        if (token.isEmpty) continue;
        final int relStart =
            _asIntMs(entry['startMs']) ?? (cursor - chunkOffsetMs);
        final int relEnd = _asIntMs(entry['endMs']) ?? (relStart + 240);
        final int absStart =
            chunkOffsetMs +
            math.max<int>(0, math.min<int>(relStart, maxChunkDurationMs));
        final int upperBound = math.max<int>(maxChunkDurationMs, relStart + 60);
        final int lowerBound = math.max<int>(
          0,
          math.min<int>(relStart + 60, upperBound),
        );
        final int absEnd =
            chunkOffsetMs +
            math.max<int>(lowerBound, math.min<int>(relEnd, upperBound));
        final int monoStart = absStart < cursor ? cursor : absStart;
        final int monoEnd = absEnd <= monoStart ? monoStart + 60 : absEnd;
        parsed.add(
          TimedTranscriptWord(word: token, startMs: monoStart, endMs: monoEnd),
        );
        cursor = monoStart;
      }
      return (
        transcript: transcript.isNotEmpty
            ? transcript
            : parsed.map((w) => w.word).join(' '),
        words: parsed,
      );
    }

    // Fallback: direct Interactions shape if returned untouched.
    final geminiWords = parseGeminiWordInfoList(
      responseMap,
      maxChunkDurationMs,
    );
    return (
      transcript: transcript.isNotEmpty
          ? transcript
          : extractGeminiOutputText(responseMap),
      words: [
        for (final w in geminiWords)
          TimedTranscriptWord(
            word: w.word,
            startMs: chunkOffsetMs + w.startMs,
            endMs: chunkOffsetMs + w.endMs,
          ),
      ],
    );
  }

  static int? _asIntMs(Object? value) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  /// Extracts exact `word_info` annotations from a Gemini Interactions response.
  @visibleForTesting
  static List<TimedTranscriptWord> parseGeminiWordInfoList(
    Map<String, dynamic> response,
    int durationMs,
  ) {
    final words = <TimedTranscriptWord>[];
    var cursorMs = 0;
    final steps = response['steps'] as List<dynamic>?;
    if (steps == null) return words;

    for (final step in steps) {
      if (step is! Map) continue;
      final contents = step['content'] as List<dynamic>?;
      if (contents == null) continue;
      for (final item in contents) {
        if (item is! Map) continue;
        final annotations = item['annotations'] as List<dynamic>?;
        if (annotations == null) continue;
        for (final ann in annotations) {
          if (ann is! Map || ann['type'] != 'word_info') continue;
          final token = (ann['text'] ?? ann['word'] ?? '').toString().trim();
          if (token.isEmpty) continue;
          final startRaw = _parseOffsetSecToMs(
            ann['start_offset'] ?? ann['startOffset'],
          );
          final endRaw = _parseOffsetSecToMs(
            ann['end_offset'] ?? ann['endOffset'],
          );
          final startMs = math.max(cursorMs, startRaw ?? cursorMs);
          final endMs = math.max(startMs + 60, endRaw ?? (startMs + 240));
          final cappedEnd = durationMs > 0
              ? math.min(endMs, durationMs)
              : endMs;
          final safeStart = math.min(startMs, math.max(0, cappedEnd - 60));
          final safeEnd = math.max(safeStart + 60, cappedEnd);
          words.add(
            TimedTranscriptWord(
              word: token,
              startMs: safeStart,
              endMs: safeEnd,
            ),
          );
          cursorMs = safeEnd;
        }
      }
    }
    return words;
  }

  @visibleForTesting
  static String extractGeminiOutputText(Map<String, dynamic> response) {
    final top = response['output_text'] ?? response['outputText'];
    if (top is String && top.trim().isNotEmpty) return top.trim();
    final parts = <String>[];
    final steps = response['steps'] as List<dynamic>?;
    if (steps != null) {
      for (final step in steps) {
        if (step is! Map) continue;
        final contents = step['content'] as List<dynamic>?;
        if (contents == null) continue;
        for (final item in contents) {
          if (item is! Map) continue;
          final t = item['text'];
          if (t is String && t.trim().isNotEmpty) {
            parts.add(t.trim());
          }
        }
      }
    }
    if (parts.isNotEmpty) return parts.join(' ');
    final outputs = response['outputs'] as List<dynamic>?;
    if (outputs != null && outputs.isNotEmpty) {
      final last = outputs.last;
      if (last is Map && last['text'] is String) {
        return (last['text'] as String).trim();
      }
    }
    return '';
  }

  static int? _parseOffsetSecToMs(Object? raw) {
    if (raw is num) return math.max(0, (raw * 1000).round());
    if (raw is String) {
      final cleaned = raw.trim().replaceFirst(
        RegExp(r's$', caseSensitive: false),
        '',
      );
      final parsed = double.tryParse(cleaned);
      if (parsed != null && parsed.isFinite) {
        return math.max(0, (parsed * 1000).round());
      }
    }
    return null;
  }

  @visibleForTesting
  static List<TimedTranscriptWord> applyRefinedSpans(
    List<TimedTranscriptWord> pass1,
    List<dynamic> rawSpans,
  ) {
    if (pass1.isEmpty || rawSpans.isEmpty) return pass1;
    final valid = <({int startIdx, int endIdx, String text})>[];
    for (final item in rawSpans) {
      if (item is! Map) continue;
      final sIdx = item['startIdx'];
      final eIdx = item['endIdx'];
      final txt = item['text'];
      if (sIdx is! int || eIdx is! int || txt is! String) continue;
      if (sIdx < 0 || eIdx < sIdx || eIdx >= pass1.length) continue;
      if (txt.trim().isEmpty) continue;
      valid.add((startIdx: sIdx, endIdx: eIdx, text: txt.trim()));
    }
    if (valid.isEmpty) return pass1;
    valid.sort((a, b) => a.startIdx.compareTo(b.startIdx));

    final merged = <TimedTranscriptWord>[];
    var nextIdx = 0;

    for (final span in valid) {
      if (span.startIdx < nextIdx) continue;
      while (nextIdx < span.startIdx) {
        merged.add(pass1[nextIdx]);
        nextIdx++;
      }
      final spanStartMs = pass1[span.startIdx].startMs;
      final spanEndMs = pass1[span.endIdx].endMs;
      final tokens = span.text
          .split(RegExp(r'\s+'))
          .where((t) => t.isNotEmpty)
          .toList();
      if (tokens.isEmpty) {
        nextIdx = span.endIdx + 1;
        continue;
      }

      final totalDur = math.max(80 * tokens.length, spanEndMs - spanStartMs);
      final totalWeight = tokens.fold<int>(
        0,
        (sum, t) => sum + math.max(1, t.length),
      );
      var cursor = spanStartMs;
      for (var k = 0; k < tokens.length; k++) {
        final tok = tokens[k];
        final isLast = k == tokens.length - 1;
        final wDur = isLast
            ? math.max(60, spanEndMs - cursor)
            : math.max(
                60,
                ((totalDur * math.max(1, tok.length)) / totalWeight).round(),
              );
        final wEnd = isLast
            ? math.max(cursor + 60, spanEndMs)
            : math.min(math.max(cursor + 60, spanEndMs), cursor + wDur);
        merged.add(
          TimedTranscriptWord(word: tok, startMs: cursor, endMs: wEnd),
        );
        cursor = wEnd;
      }
      nextIdx = span.endIdx + 1;
    }

    while (nextIdx < pass1.length) {
      merged.add(pass1[nextIdx]);
      nextIdx++;
    }

    var floor = 0;
    return [
      for (final w in merged)
        () {
          final start = math.max(floor, w.startMs);
          final end = math.max(start + 60, w.endMs);
          floor = start;
          return TimedTranscriptWord(word: w.word, startMs: start, endMs: end);
        }(),
    ];
  }

  static List<String> toGeminiBcp47Codes(String languageCode) {
    return switch (languageCode.trim().toLowerCase()) {
      'auto' => const [],
      'hinglish' => const ['hi-IN', 'en-IN'],
      'hi' => const ['hi-IN'],
      'en' => const ['en-IN', 'en-US'],
      'mr' => const ['mr-IN'],
      'ta' => const ['ta-IN'],
      'te' => const ['te-IN'],
      'bn' => const ['bn-IN'],
      'gu' => const ['gu-IN'],
      'kn' => const ['kn-IN'],
      'ml' => const ['ml-IN'],
      'pa' => const ['pa-IN'],
      'as' => const ['as-IN'],
      'or' => const ['or-IN'],
      'ne' => const ['ne-NP'],
      'es' => const ['es-US', 'es-419'],
      'fr' => const ['fr-FR'],
      'de' => const ['de-DE'],
      'ja' => const ['ja-JP'],
      'ko' => const ['ko-KR'],
      'zh' => const ['cmn-Hans-CN'],
      'ar' => const ['ar-EG'],
      'pt' => const ['pt-BR', 'pt-PT'],
      'ru' => const ['ru-RU'],
      'id' => const ['id-ID'],
      'it' => const ['it-IT'],
      'tr' => const ['tr-TR'],
      'vi' => const ['vi-VN'],
      'th' => const ['th-TH'],
      _ => const [],
    };
  }

  static String _buildDevRefinementPrompt(
    String languageCode,
    String indexedWords,
  ) {
    final normalized = languageCode.trim().toLowerCase();
    final targetInfo = WhisperLanguages.byCode(normalized);
    final targetLabel = normalized == 'hinglish'
        ? 'Hinglish (natural Hindi + English in Roman/Latin script, NO Devanagari)'
        : targetInfo.code == normalized
        ? '${targetInfo.name} (${targetInfo.nativeName})'
        : normalized;

    final scriptRule = switch (normalized) {
      'hinglish' =>
        "Convert or translate EVERY spoken phrase into crisp creator Hinglish in Roman/Latin script (e.g. 'Namaste dosto, aaj ka video dekhna'). Never output Devanagari.",
      'auto' =>
        'Keep the naturally spoken language and script faithfully, fixing phonetic typos, proper nouns, slang, and punctuation.',
      _ =>
        'CRITICAL: Output EVERY caption span STRICTLY in $targetLabel. If the Pass-1 transcript is in a different language or script (such as Hindi when $targetLabel is requested), TRANSLATE the meaning faithfully clause-by-clause into fluent $targetLabel. Never leave foreign source words or script untranslated.',
    };
    return [
      'You are an expert Bitz AI video subtitle translator & editor.',
      scriptRule,
      "Return JSON containing an ordered 'spans' array covering indices 0..N-1 cleanly in chronological order.",
      'Keep spans tight (1 to 6 spoken words mapped per phrase) so word-level timestamps remain synced to speech.',
      '',
      'Pass-1 indexed words:\n$indexedWords',
    ].join('\n');
  }

  @override
  Future<List<CaptionCue>> translateCues({
    required List<CaptionCue> cues,
    required String targetLanguageCode,
  }) async {
    if (cues.isEmpty) return const [];

    final online = await _isOnline();
    if (!online) {
      throw StateError('Internet connection required to translate captions.');
    }

    final payloadCues = [
      for (final c in cues)
        {'id': c.id, 'text': c.text, 'startMs': c.startMs, 'endMs': c.endMs},
    ];

    Map<String, dynamic> responseMap;
    if (translateInvoker != null) {
      responseMap = await translateInvoker!(
        cues: payloadCues,
        targetLanguageCode: targetLanguageCode,
      );
    } else if (_devGeminiApiKey.isNotEmpty) {
      return _translateCuesDirectDevGemini(cues, targetLanguageCode);
    } else {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.isAnonymous) {
        throw StateError(
          'Please sign in with Google to translate Bitz AI captions.',
        );
      }

      final callable = FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable(
            'translateCaptions',
            options: HttpsCallableOptions(timeout: const Duration(minutes: 2)),
          );
      try {
        final res = await callable.call<Map<dynamic, dynamic>>({
          'cues': payloadCues,
          'targetLanguageCode': targetLanguageCode,
        });
        responseMap = Map<String, dynamic>.from(res.data);
      } on FirebaseFunctionsException catch (e) {
        if (e.code == 'unauthenticated' || e.code == 'permission-denied') {
          throw StateError(
            'Google Sign-In required. Please sign in and try again.',
          );
        }
        throw StateError(
          e.message ?? 'Caption translation failed (${e.code}).',
        );
      }
    }

    final rawList = responseMap['cues'] as List<dynamic>? ?? const [];
    if (rawList.isEmpty) return cues;

    final out = <CaptionCue>[];
    for (var i = 0; i < cues.length; i++) {
      final orig = cues[i];
      if (i >= rawList.length || rawList[i] is! Map) {
        out.add(orig);
        continue;
      }
      final row = rawList[i] as Map;
      final nextText = (row['text'] as String? ?? orig.text).trim();
      final finalText = nextText.isEmpty ? orig.text : nextText;
      final rawWords = row['words'] as List<dynamic>?;
      final parsedWords = <WordTiming>[];
      if (rawWords != null) {
        for (final w in rawWords) {
          if (w is! Map) continue;
          final wText = (w['word'] ?? '').toString().trim();
          if (wText.isEmpty) continue;
          final sMs = _asIntMs(w['startMs']) ?? orig.startMs;
          final eMs = _asIntMs(w['endMs']) ?? math.max(sMs + 60, orig.endMs);
          parsedWords.add(
            WordTiming(
              word: wText,
              startMs: sMs,
              endMs: math.max(sMs + 60, eMs),
            ),
          );
        }
      }
      out.add(
        orig.copyWith(
          text: finalText,
          words: parsedWords.isNotEmpty
              ? parsedWords
              : CaptionCue.estimateWordTimings(
                  text: finalText,
                  startMs: orig.startMs,
                  endMs: orig.endMs,
                ),
        ),
      );
    }
    return out;
  }

  Future<List<CaptionCue>> _translateCuesDirectDevGemini(
    List<CaptionCue> cues,
    String targetLanguageCode,
  ) async {
    final targetInfo = WhisperLanguages.byCode(targetLanguageCode);
    final targetLabel = targetLanguageCode.trim().toLowerCase() == 'hinglish'
        ? 'Hinglish (Roman Hindi + English script, NO Devanagari)'
        : '${targetInfo.name} (${targetInfo.nativeName})';

    final indexedLines = [
      for (var i = 0; i < cues.length; i++)
        '$i: ${cues[i].text.replaceAll(RegExp(r'\s+'), ' ').trim()}',
    ].join('\n');

    final resp = await _dio.post<dynamic>(
      _geminiInteractionsUrl,
      cancelToken: _activeDioCancel,
      options: Options(
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': _devGeminiApiKey,
        },
        receiveTimeout: const Duration(seconds: 45),
      ),
      data: {
        'model': 'gemini-3.5-flash-lite',
        'input': [
          'You are an expert Bitz AI subtitle translator.',
          'Translate EVERY numbered line strictly into fluent, concise $targetLabel.',
          'Return JSON with items [{index, text}] for indices 0..${cues.length - 1}.',
          '',
          indexedLines,
        ].join('\n'),
        'response_format': {
          'type': 'text',
          'mime_type': 'application/json',
          'schema': {
            'type': 'object',
            'properties': {
              'items': {
                'type': 'array',
                'items': {
                  'type': 'object',
                  'properties': {
                    'index': {'type': 'integer'},
                    'text': {'type': 'string'},
                  },
                  'required': ['index', 'text'],
                },
              },
            },
            'required': ['items'],
          },
        },
      },
    );

    final jsonText = extractGeminiOutputText(
      Map<String, dynamic>.from(resp.data as Map),
    );
    final translatedByIdx = <int, String>{};
    if (jsonText.isNotEmpty) {
      final decoded = jsonDecode(jsonText) as Map<String, dynamic>;
      final items = decoded['items'] as List<dynamic>? ?? const [];
      for (final item in items) {
        if (item is! Map) continue;
        final idx = item['index'];
        final txt = item['text'];
        if (idx is int && txt is String && txt.trim().isNotEmpty) {
          translatedByIdx[idx] = txt.trim();
        }
      }
    }
    return [
      for (var i = 0; i < cues.length; i++)
        () {
          final orig = cues[i];
          final nextText = translatedByIdx[i] ?? orig.text;
          return orig.copyWith(
            text: nextText,
            words: CaptionCue.estimateWordTimings(
              text: nextText,
              startMs: orig.startMs,
              endMs: orig.endMs,
            ),
          );
        }(),
    ];
  }

  Future<void> _cleanupStaleWorkFiles(Directory workDir) async {
    try {
      if (!await workDir.exists()) return;
      final cutoff = DateTime.now().subtract(const Duration(minutes: 2));
      await for (final entity in workDir.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        if (!name.startsWith('audio_') && !name.startsWith('cloud_audio_')) {
          continue;
        }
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
      // Ignore temp cleanup errors.
    }
  }
}
