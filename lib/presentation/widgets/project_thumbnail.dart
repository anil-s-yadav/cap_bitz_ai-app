import 'dart:io';

import 'package:flutter/material.dart';

import '../../domain/entities/media_video_item.dart';
import 'mock_video_canvas.dart';

/// Renders an extracted real video thumbnail when available, falling back cleanly
/// to [MockVideoCanvas] for starter templates and tests.
class ProjectThumbnail extends StatelessWidget {
  const ProjectThumbnail({
    super.key,
    required this.sceneKind,
    this.thumbnailPath,
    this.compact = true,
  });

  final MockSceneKind sceneKind;
  final String? thumbnailPath;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final path = thumbnailPath;
    if (path != null && path.isNotEmpty) {
      final file = File(path);
      if (file.existsSync()) {
        return Image.file(
          file,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) =>
              MockVideoCanvas(sceneKind: sceneKind, compact: compact),
        );
      }
    }
    return MockVideoCanvas(sceneKind: sceneKind, compact: compact);
  }
}
