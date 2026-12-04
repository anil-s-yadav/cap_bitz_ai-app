import 'dart:async';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new_full/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/return_code.dart';
import 'package:path/path.dart' as p;

import 'device_storage_service.dart';

/// Metadata inspected from a real video file via FFprobe.
class MediaProbeResult {
  const MediaProbeResult({
    required this.durationMs,
    required this.width,
    required this.height,
    required this.hasAudioTrack,
  });

  final int durationMs;
  final int width;
  final int height;
  final bool hasAudioTrack;
}

/// Probes real video files via FFprobe and extracts cached thumbnails via FFmpeg.
class MediaProbeService {
  MediaProbeService(this._storageService);

  final DeviceStorageService _storageService;

  Future<MediaProbeResult> probeVideo(String videoPath) async {
    final session = await FFprobeKit.getMediaInformation(videoPath);
    final info = session.getMediaInformation();
    if (info == null) {
      throw StateError('Could not read media metadata for $videoPath.');
    }

    final durationSeconds = double.tryParse(info.getDuration() ?? '') ?? 0.0;
    final durationMs = (durationSeconds * 1000).round().clamp(500, 36000000);

    var width = 1080;
    var height = 1920;
    var hasAudio = false;

    final streams = info.getStreams();
    for (final stream in streams) {
      final type = stream.getType();
      if (type == 'video') {
        var w = stream.getWidth() ?? 1080;
        var h = stream.getHeight() ?? 1920;
        final props = stream.getAllProperties();
        final tags = props?['tags'];
        if (tags is Map) {
          final rotateRaw = tags['rotate']?.toString();
          if (rotateRaw == '90' || rotateRaw == '270' || rotateRaw == '-90') {
            final swap = w;
            w = h;
            h = swap;
          }
        }
        if (w > 0 && h > 0) {
          width = w;
          height = h;
        }
      } else if (type == 'audio') {
        hasAudio = true;
      }
    }

    return MediaProbeResult(
      durationMs: durationMs,
      width: width,
      height: height,
      hasAudioTrack: hasAudio,
    );
  }

  /// Returns an existing or newly extracted JPEG thumbnail path for [videoPath].
  Future<String?> ensureThumbnail(String videoPath, {int seekMs = 500}) async {
    final sourceFile = File(videoPath);
    if (!await sourceFile.exists()) return null;

    final thumbsDir = await _storageService.getThumbnailsDirectory();
    final hash = _stableHash(videoPath);
    final outPath = p.join(thumbsDir.path, 'thumb_$hash.jpg');
    final outFile = File(outPath);
    if (await outFile.exists() && await outFile.length() > 0) {
      return outPath;
    }

    final seekSec = (seekMs / 1000.0).toStringAsFixed(2);
    final completer = Completer<bool>();
    await FFmpegKit.executeWithArgumentsAsync(
      [
        '-y',
        '-ss',
        seekSec,
        '-i',
        videoPath,
        '-vframes',
        '1',
        '-vf',
        'scale=480:-2',
        '-q:v',
        '4',
        outPath,
      ],
      (session) async {
        final rc = await session.getReturnCode();
        if (!completer.isCompleted) {
          completer.complete(ReturnCode.isSuccess(rc));
        }
      },
    );

    final ok = await completer.future;
    if (ok && await outFile.exists() && await outFile.length() > 0) {
      return outPath;
    }
    return null;
  }

  String _stableHash(String input) {
    var hash = 0x811c9dc5;
    for (final unit in input.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }
}
