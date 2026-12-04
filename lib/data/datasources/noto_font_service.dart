import 'dart:io';

import 'package:ffmpeg_kit_flutter_new_full/ffmpeg_kit_config.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Copies bundled Noto Sans & Indic fonts to app storage and registers them
/// with FFmpeg/libass so burn-in captions render without missing-glyph tofu boxes.
class NotoFontService {
  static const List<String> _fontAssets = [
    'NotoSans-Bold.ttf',
    'NotoSansBengali-Bold.ttf',
    'NotoSansDevanagari-Bold.ttf',
    'NotoSansGujarati-Bold.ttf',
    'NotoSansTamil-Bold.ttf',
    'NotoSansTelugu-Bold.ttf',
  ];

  String? _fontsDirPath;
  bool _initialized = false;

  Future<String> ensureInitialized() async {
    if (_initialized && _fontsDirPath != null) {
      return _fontsDirPath!;
    }

    final supportDir = await getApplicationSupportDirectory();
    final fontsDir = Directory(p.join(supportDir.path, 'fonts'));
    if (!await fontsDir.exists()) {
      await fontsDir.create(recursive: true);
    }

    for (final fileName in _fontAssets) {
      final outFile = File(p.join(fontsDir.path, fileName));
      if (!await outFile.exists() || await outFile.length() == 0) {
        final byteData = await rootBundle.load('assets/fonts/$fileName');
        await outFile.writeAsBytes(
          byteData.buffer.asUint8List(
            byteData.offsetInBytes,
            byteData.lengthInBytes,
          ),
          flush: true,
        );
      }
    }

    await FFmpegKitConfig.setFontDirectoryList([fontsDir.path]);
    _fontsDirPath = fontsDir.path;
    _initialized = true;
    return fontsDir.path;
  }
}
