import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../domain/entities/media_video_item.dart';

enum MediaPickSource { gallery, files }

class MediaPickOutcome {
  const MediaPickOutcome({
    this.item,
    this.errorMessage,
    this.permanentlyDenied = false,
  });

  final MediaVideoItem? item;
  final String? errorMessage;
  final bool permanentlyDenied;
}

/// Handles storage/photo permissions plus native Gallery & File video picking,
/// probing and registering picked files cleanly in SQLite.
class MediaPickerService {
  MediaPickerService({required this._onImportFile});

  final Future<MediaVideoItem> Function(
    String path, {
    String suggestedLanguageCode,
  })
  _onImportFile;

  Future<MediaPickOutcome> pickVideo({
    required MediaPickSource source,
    String suggestedLanguageCode = 'auto',
  }) async {
    final permCheck = await _ensureReadPermission();
    if (permCheck != null) return permCheck;

    String? pickedPath;
    try {
      if (source == MediaPickSource.gallery) {
        final picker = ImagePicker();
        final xFile = await picker.pickVideo(source: ImageSource.gallery);
        pickedPath = xFile?.path;
      } else {
        final platformFile = await FilePicker.pickFile(type: FileType.video);
        pickedPath = platformFile?.path;
      }
    } catch (e) {
      return MediaPickOutcome(
        errorMessage: 'Could not open system picker: ${e.toString()}',
      );
    }

    if (pickedPath == null || pickedPath.isEmpty) {
      return const MediaPickOutcome();
    }

    try {
      final item = await _onImportFile(
        pickedPath,
        suggestedLanguageCode: suggestedLanguageCode,
      );
      return MediaPickOutcome(item: item);
    } catch (e) {
      return MediaPickOutcome(
        errorMessage: e.toString().replaceFirst('Bad state: ', ''),
      );
    }
  }

  Future<MediaPickOutcome?> _ensureReadPermission() async {
    try {
      if (Platform.isAndroid) {
        var status = await Permission.videos.status;
        if (!status.isGranted && !status.isLimited) {
          status = await Permission.videos.request();
        }
        if (status.isGranted || status.isLimited) return null;

        // Pre-Android 13 fallback to READ_EXTERNAL_STORAGE.
        var storageStatus = await Permission.storage.status;
        if (!storageStatus.isGranted) {
          storageStatus = await Permission.storage.request();
        }
        if (storageStatus.isGranted) return null;

        final permanent =
            status.isPermanentlyDenied || storageStatus.isPermanentlyDenied;
        return MediaPickOutcome(
          errorMessage: permanent
              ? 'Video permission permanently denied. Enable Photos & Videos permission in App Settings.'
              : 'Storage / video permission is required to import videos from your device.',
          permanentlyDenied: permanent,
        );
      } else if (Platform.isIOS) {
        var status = await Permission.photos.status;
        if (!status.isGranted && !status.isLimited) {
          status = await Permission.photos.request();
        }
        if (status.isGranted || status.isLimited) return null;
        return MediaPickOutcome(
          errorMessage: status.isPermanentlyDenied
              ? 'Photos permission permanently denied. Enable Photos access in iOS Settings.'
              : 'Photos library permission is required to import videos.',
          permanentlyDenied: status.isPermanentlyDenied,
        );
      }
    } catch (_) {
      // Desktop / test environment without permission_handler native channel.
    }
    return null;
  }
}
