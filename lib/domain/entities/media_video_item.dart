import 'package:equatable/equatable.dart';

enum MockSceneKind {
  stormyPowerline,
  techPodcast,
  streetVlog,
  productLaunch,
  hindiMotivation,
  cookingReel,
}

/// Represents a pickable video item from the device gallery (or mock media).
class MediaVideoItem extends Equatable {
  const MediaVideoItem({
    required this.id,
    required this.title,
    required this.filePath,
    required this.durationMs,
    required this.width,
    required this.height,
    required this.sceneKind,
    required this.suggestedLanguageCode,
    this.hasAudioTrack = true,
    this.thumbnailPath,
  });

  final String id;
  final String title;
  final String filePath;
  final int durationMs;
  final int width;
  final int height;
  final MockSceneKind sceneKind;
  final String suggestedLanguageCode;
  final bool hasAudioTrack;
  final String? thumbnailPath;

  bool get isPortrait => height >= width;
  String get resolutionLabel => '${width}x$height';

  @override
  List<Object?> get props => [
    id,
    title,
    filePath,
    durationMs,
    width,
    height,
    sceneKind,
    suggestedLanguageCode,
    hasAudioTrack,
    thumbnailPath,
  ];
}
