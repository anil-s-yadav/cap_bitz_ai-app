import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new_full/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/return_code.dart';
import 'package:gal/gal.dart';
import 'package:path/path.dart' as p;

import '../../core/utils/subtitle_formatter.dart';
import '../../domain/entities/caption_project.dart';
import '../../domain/entities/whisper_language.dart';
import '../../domain/repositories/export_repository.dart';
import '../datasources/device_storage_service.dart';
import '../datasources/media_probe_service.dart';
import '../datasources/noto_font_service.dart';

/// Real FFmpeg MP4 subtitle burn-in + gallery save + optional `.srt` export.
class FfmpegExportRepository implements ExportRepository {
  FfmpegExportRepository({
    required this._fontService,
    required this._storageService,
    required this._mediaProbeService,
  });

  final NotoFontService _fontService;
  final DeviceStorageService _storageService;
  final MediaProbeService _mediaProbeService;

  bool _cancelled = false;
  int? _activeSessionId;

  @override
  Future<void> cancelExport() async {
    _cancelled = true;
    final id = _activeSessionId;
    if (id != null) {
      await FFmpegKit.cancel(id);
      _activeSessionId = null;
    }
  }

  @override
  Stream<ExportProgressUpdate> exportProject({
    required CaptionProject project,
    required ExportResolution resolution,
    required bool includeSrt,
  }) {
    _cancelled = false;
    final controller = StreamController<ExportProgressUpdate>();

    () async {
      File? assFile;
      File? mp4File;
      File? srtFile;

      try {
        final sourceFile = File(project.videoPath);
        if (!await sourceFile.exists()) {
          throw StateError(
            'Cannot export sample video because the source file is not on device. Import a video from Gallery first.',
          );
        }

        controller.add(
          const ExportProgressUpdate(
            progress: 0.02,
            statusLabel: 'Preparing subtitle fonts & render settings...',
          ),
        );

        final fontsDir = await _fontService.ensureInitialized();
        final probe = await _mediaProbeService.probeVideo(project.videoPath);
        final (outW, outH) = _computeTargetDimensions(
          sourceWidth: probe.width,
          sourceHeight: probe.height,
          resolution: resolution,
        );

        final workDir = await _storageService.getWorkTempDirectory();
        final exportsDir = await _storageService.getExportsDirectory();
        final stamp = DateTime.now().millisecondsSinceEpoch;
        final safeStem = _sanitizeStem(project.title);

        assFile = File(p.join(workDir.path, 'burn_$stamp.ass'));
        mp4File = File(p.join(exportsDir.path, '${safeStem}_$stamp.mp4'));
        if (includeSrt) {
          srtFile = File(p.join(exportsDir.path, '${safeStem}_$stamp.srt'));
        }

        final assContent = SubtitleFormatter.toAss(
          cues: project.cues,
          style: project.style,
          videoWidth: outW,
          videoHeight: outH,
        );
        await assFile.writeAsString(assContent, encoding: utf8, flush: true);

        if (_cancelled) {
          await controller.close();
          return;
        }

        final vf =
            "scale=$outW:$outH,ass='${_escapeFilterPath(assFile.path)}':fontsdir='${_escapeFilterPath(fontsDir)}'";
        final audioArgs = probe.hasAudioTrack
            ? ['-c:a', 'aac', '-b:a', '192k', '-movflags', '+faststart']
            : ['-an', '-movflags', '+faststart'];

        final primaryVideoArgs = Platform.isAndroid
            ? ['-c:v', 'h264_mediacodec', '-b:v', '6M']
            : Platform.isIOS
            ? ['-c:v', 'h264_videotoolbox', '-b:v', '6M']
            : ['-c:v', 'mpeg4', '-q:v', '3'];

        var success = await _runFfmpegRender(
          inputPath: project.videoPath,
          vfFilter: vf,
          videoArgs: primaryVideoArgs,
          audioArgs: audioArgs,
          outputPath: mp4File.path,
          durationMs: probe.durationMs,
          controller: controller,
        );

        // Fallback to software MPEG-4 if hardware encoder is unsupported on device
        if (!success && !_cancelled && primaryVideoArgs[1] != 'mpeg4') {
          if (await mp4File.exists()) await mp4File.delete();
          controller.add(
            const ExportProgressUpdate(
              progress: 0.08,
              statusLabel: 'Switching to compatibility video encoder...',
            ),
          );
          success = await _runFfmpegRender(
            inputPath: project.videoPath,
            vfFilter: vf,
            videoArgs: ['-c:v', 'mpeg4', '-q:v', '3'],
            audioArgs: audioArgs,
            outputPath: mp4File.path,
            durationMs: probe.durationMs,
            controller: controller,
          );
        }

        if (_cancelled) {
          if (await mp4File.exists()) await mp4File.delete();
          await controller.close();
          return;
        }

        if (!success ||
            !await mp4File.exists() ||
            await mp4File.length() < 1024) {
          throw StateError(
            'Video export failed during subtitle burn-in rendering.',
          );
        }

        controller.add(
          const ExportProgressUpdate(
            progress: 0.94,
            statusLabel: 'Saving MP4 to device Gallery...',
          ),
        );

        try {
          await Gal.putVideo(mp4File.path, album: 'CapBitz');
        } on GalException catch (e) {
          throw StateError(
            'Could not save video to Gallery: ${e.type.message}',
          );
        }

        String? finalSrtPath;
        if (srtFile != null) {
          final srtContent = SubtitleFormatter.toSrt(
            project.cues,
            uppercase: project.style.isUppercase,
          );
          await srtFile.writeAsString(srtContent, encoding: utf8, flush: true);
          finalSrtPath = srtFile.path;
        }

        if (!controller.isClosed) {
          controller.add(
            ExportProgressUpdate(
              progress: 1.0,
              statusLabel: 'Saved to CapBitz album!',
              outputVideoPath: mp4File.path,
              outputSrtPath: finalSrtPath,
              isCompleted: true,
            ),
          );
        }
      } catch (e, st) {
        if (!_cancelled && !controller.isClosed) {
          controller.addError(e, st);
        }
      } finally {
        try {
          if (assFile != null && await assFile.exists()) {
            await assFile.delete();
          }
        } catch (_) {}
        if (!controller.isClosed) {
          await controller.close();
        }
      }
    }();

    return controller.stream;
  }

  Future<bool> _runFfmpegRender({
    required String inputPath,
    required String vfFilter,
    required List<String> videoArgs,
    required List<String> audioArgs,
    required String outputPath,
    required int durationMs,
    required StreamController<ExportProgressUpdate> controller,
  }) async {
    final completer = Completer<int?>();
    final safeDuration = durationMs.clamp(500, 36000000);

    final session = await FFmpegKit.executeWithArgumentsAsync(
      [
        '-y',
        '-i',
        inputPath,
        '-vf',
        vfFilter,
        ...videoArgs,
        ...audioArgs,
        outputPath,
      ],
      (completed) async {
        final rc = await completed.getReturnCode();
        if (!completer.isCompleted) {
          completer.complete(rc?.getValue());
        }
      },
      null,
      (stats) {
        if (_cancelled || controller.isClosed) return;
        final ratio = (stats.getTime() / safeDuration).clamp(0.0, 0.90);
        final pct = (ratio * 100).round();
        controller.add(
          ExportProgressUpdate(
            progress: 0.05 + (ratio * 0.87),
            statusLabel: 'Burning captions into video... $pct%',
          ),
        );
      },
    );

    _activeSessionId = session.getSessionId();
    final rc = await completer.future;
    _activeSessionId = null;

    if (rc == null) return false;
    return ReturnCode.isSuccess(ReturnCode(rc));
  }

  (int, int) _computeTargetDimensions({
    required int sourceWidth,
    required int sourceHeight,
    required ExportResolution resolution,
  }) {
    final aspect = sourceWidth / sourceHeight;
    final int shortSideTarget = switch (resolution) {
      ExportResolution.original =>
        sourceWidth < sourceHeight ? sourceWidth : sourceHeight,
      ExportResolution.p1080 => 1080,
      ExportResolution.p720 => 720,
    };

    late int w;
    late int h;
    if (sourceHeight >= sourceWidth) {
      w = shortSideTarget;
      h = (shortSideTarget / aspect).round();
    } else {
      h = shortSideTarget;
      w = (shortSideTarget * aspect).round();
    }
    return ((w.clamp(128, 3840)) & ~1, (h.clamp(128, 3840)) & ~1);
  }

  String _escapeFilterPath(String rawPath) {
    return rawPath
        .replaceAll('\\', '/')
        .replaceAll(':', r'\:')
        .replaceAll("'", r"\'");
  }

  String _sanitizeStem(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_');
    return cleaned.isEmpty ? 'capbitz_export' : cleaned;
  }
}
