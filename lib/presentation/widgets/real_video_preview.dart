import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../domain/entities/media_video_item.dart';
import 'project_thumbnail.dart';

/// Displays a real local video file via [VideoPlayerController], falling back to
/// [ProjectThumbnail] / [MockVideoCanvas] when the asset is missing or sample-only.
class RealVideoPreview extends StatefulWidget {
  const RealVideoPreview({
    super.key,
    required this.videoPath,
    required this.sceneKind,
    this.thumbnailPath,
    this.isPlaying = false,
    this.isMuted = false,
    this.positionMs,
  });

  final String videoPath;
  final MockSceneKind sceneKind;
  final String? thumbnailPath;
  final bool isPlaying;
  final bool isMuted;
  final int? positionMs;

  @override
  State<RealVideoPreview> createState() => _RealVideoPreviewState();
}

class _RealVideoPreviewState extends State<RealVideoPreview> {
  VideoPlayerController? _controller;
  bool _initialized = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  @override
  void didUpdateWidget(covariant RealVideoPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoPath != widget.videoPath) {
      _disposeController();
      _initController();
      return;
    }

    final ctrl = _controller;
    if (ctrl == null || !_initialized) return;

    if (oldWidget.isMuted != widget.isMuted) {
      ctrl.setVolume(widget.isMuted ? 0.0 : 1.0);
    }

    if (oldWidget.isPlaying != widget.isPlaying) {
      if (widget.isPlaying) {
        ctrl.play();
      } else {
        ctrl.pause();
      }
    }
  }

  Future<void> _initController() async {
    final file = File(widget.videoPath);
    if (!file.existsSync()) {
      setState(() {
        _initialized = false;
        _failed = true;
      });
      return;
    }

    final controller = VideoPlayerController.file(file);
    _controller = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(widget.isMuted ? 0.0 : 1.0);
      if (widget.positionMs != null) {
        await controller.seekTo(Duration(milliseconds: widget.positionMs!));
      }
      if (widget.isPlaying) {
        await controller.play();
      }
      if (mounted && _controller == controller) {
        setState(() {
          _initialized = true;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted && _controller == controller) {
        setState(() {
          _initialized = false;
          _failed = true;
        });
      }
    }
  }

  void _disposeController() {
    _controller?.dispose();
    _controller = null;
    _initialized = false;
    _failed = false;
  }

  @override
  void dispose() {
    _disposeController();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    if (_initialized && ctrl != null && !_failed) {
      return FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: ctrl.value.size.width > 0 ? ctrl.value.size.width : 1080,
          height: ctrl.value.size.height > 0 ? ctrl.value.size.height : 1920,
          child: VideoPlayer(ctrl),
        ),
      );
    }
    return ProjectThumbnail(
      sceneKind: widget.sceneKind,
      thumbnailPath: widget.thumbnailPath,
      compact: false,
    );
  }
}
