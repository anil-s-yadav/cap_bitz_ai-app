import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Queries real device free disk space and manages CapBitz workspace directories.
class DeviceStorageService {
  static const MethodChannel _channel = MethodChannel(
    'com.otterbitz.capbitz/device_info',
  );

  /// Returns free bytes on internal app storage, or `null` if unavailable.
  Future<int?> getAvailableStorageBytes() async {
    try {
      final result = await _channel.invokeMethod<dynamic>(
        'getAvailableStorageBytes',
      );
      if (result is int) return result;
      if (result is num) return result.toInt();
      return null;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<double> getAvailableStorageGb({double fallback = 0.0}) async {
    final bytes = await getAvailableStorageBytes();
    if (bytes == null || bytes < 0) return fallback;
    return bytes / (1024 * 1024 * 1024);
  }

  Future<Directory> getModelsDirectory() async {
    final supportDir = await getApplicationSupportDirectory();
    final dir = Directory(p.join(supportDir.path, 'models'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> getWorkTempDirectory() async {
    final tempDir = await getTemporaryDirectory();
    final dir = Directory(p.join(tempDir.path, 'capbitz_work'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> getExportsDirectory() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docsDir.path, 'capbitz_exports'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> getThumbnailsDirectory() async {
    final supportDir = await getApplicationSupportDirectory();
    final dir = Directory(p.join(supportDir.path, 'thumbs'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<double> getCacheSizeMb() async {
    try {
      final workDir = await getWorkTempDirectory();
      final totalBytes = await _directorySizeBytes(workDir);
      return totalBytes / (1024 * 1024);
    } catch (_) {
      return 0.0;
    }
  }

  Future<void> clearWorkCache() async {
    try {
      final workDir = await getWorkTempDirectory();
      if (await workDir.exists()) {
        await for (final entity in workDir.list(followLinks: false)) {
          await entity.delete(recursive: true);
        }
      }
    } catch (_) {
      // Best-effort cleanup; ignore locked temp files.
    }
  }

  Future<int> _directorySizeBytes(Directory dir) async {
    if (!await dir.exists()) return 0;
    var sum = 0;
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        sum += await entity.length();
      }
    }
    return sum;
  }
}
