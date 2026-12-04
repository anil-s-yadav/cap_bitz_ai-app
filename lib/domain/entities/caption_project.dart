import 'package:equatable/equatable.dart';
import 'caption_cue.dart';
import 'caption_style_config.dart';
import 'media_video_item.dart';

export 'media_video_item.dart';

/// Complete CapBitz captioning project stored locally.
class CaptionProject extends Equatable {
  const CaptionProject({
    required this.id,
    required this.title,
    required this.videoPath,
    required this.durationMs,
    required this.width,
    required this.height,
    required this.languageCode,
    required this.density,
    required this.modelId,
    required this.cues,
    required this.style,
    required this.lastEdited,
    required this.sceneKind,
    this.headlineBanner,
    this.thumbnailPath,
  });

  final String id;
  final String title;
  final String videoPath;
  final int durationMs;
  final int width;
  final int height;
  final String languageCode;
  final CaptionDensity density;
  final String modelId;
  final List<CaptionCue> cues;
  final CaptionStyleConfig style;
  final DateTime lastEdited;
  final MockSceneKind sceneKind;
  final String? headlineBanner;
  final String? thumbnailPath;

  bool get isPortrait => height >= width;

  CaptionProject copyWith({
    String? title,
    String? languageCode,
    CaptionDensity? density,
    String? modelId,
    List<CaptionCue>? cues,
    CaptionStyleConfig? style,
    DateTime? lastEdited,
    String? headlineBanner,
    String? thumbnailPath,
  }) {
    return CaptionProject(
      id: id,
      title: title ?? this.title,
      videoPath: videoPath,
      durationMs: durationMs,
      width: width,
      height: height,
      languageCode: languageCode ?? this.languageCode,
      density: density ?? this.density,
      modelId: modelId ?? this.modelId,
      cues: cues ?? this.cues,
      style: style ?? this.style,
      lastEdited: lastEdited ?? this.lastEdited,
      sceneKind: sceneKind,
      headlineBanner: headlineBanner ?? this.headlineBanner,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
    );
  }

  @override
  List<Object?> get props => [
    id,
    title,
    videoPath,
    durationMs,
    width,
    height,
    languageCode,
    density,
    modelId,
    cues,
    style,
    lastEdited,
    sceneKind,
    headlineBanner,
    thumbnailPath,
  ];
}
