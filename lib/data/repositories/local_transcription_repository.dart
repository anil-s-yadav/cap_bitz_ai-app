import 'dart:async';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new_full/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/return_code.dart';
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

/// On-device transcription pipeline combining FFmpeg 16kHz PCM audio extraction
/// and Whisper GGML C++ inference (`maxContext: 0`, anti-hallucination guard).
class LocalTranscriptionRepository implements TranscriptionRepository {
  LocalTranscriptionRepository({
    required this._modelRepository,
    required this._storageService,
    required this._mediaProbeService,
  });

  final LocalModelRepository _modelRepository;
  final DeviceStorageService _storageService;
  final MediaProbeService _mediaProbeService;

  bool _cancelled = false;
  int? _activeFfmpegSessionId;
  List<CaptionCue> _lastGeneratedCues = const [];

  @override
  List<CaptionCue> getLastGeneratedCues() => _lastGeneratedCues;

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

        controller.add(
          const ProcessingProgressUpdate(
            stage: ProcessingStage.transcribingLocally,
            progress: 0.30,
            statusLine: 'Running speech recognition...',
          ),
        );

        var lastProgress = 0.30;
        var reportedFromNative = false;
        whisperPulseTimer = Timer.periodic(const Duration(seconds: 2), (_) {
          if (_cancelled || controller.isClosed || reportedFromNative) return;
          if (lastProgress < 0.85) {
            lastProgress = (lastProgress + 0.04).clamp(0.30, 0.85);
            controller.add(
              ProcessingProgressUpdate(
                stage: ProcessingStage.transcribingLocally,
                progress: lastProgress,
                statusLine: 'Recognizing spoken words...',
              ),
            );
          }
        });

        final spec = WhisperModelCatalog.byId(modelId);
        final whisper = Whisper(model: spec?.whisperModel ?? WhisperModel.base);
        final threads = Platform.numberOfProcessors.clamp(2, 6);

        final response = await whisper.transcribe(
          modelPath: modelPath,
          transcribeRequest: TranscribeRequest(
            audio: wavFile.path,
            language: languageCode == 'auto' ? 'auto' : languageCode,
            isTranslate: false,
            threads: threads,
            isNoTimestamps: false,
            splitOnWord: true,
            noContext: true,
            maxContext: 0,
            suppressNonSpeechTokens: true,
          ),
          onProgress: (percent) {
            reportedFromNative = true;
            if (_cancelled || controller.isClosed) return;
            final mapped = 0.30 + ((percent.clamp(0, 100) / 100.0) * 0.58);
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
        );

        whisperPulseTimer.cancel();
        whisperPulseTimer = null;

        if (_cancelled) {
          await controller.close();
          return;
        }

        controller.add(
          const ProcessingProgressUpdate(
            stage: ProcessingStage.preparingCaptions,
            progress: 0.92,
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
}
