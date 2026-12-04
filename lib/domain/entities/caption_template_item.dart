import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

import 'caption_cue.dart';
import 'caption_project.dart';
import 'caption_style_config.dart';

enum CaptionTemplateCategory {
  all,
  hindiIndic,
  activeWord,
  boldHook,
  pillCard,
  minimal,
}

extension CaptionTemplateCategoryInfo on CaptionTemplateCategory {
  String get label => switch (this) {
    CaptionTemplateCategory.all => 'All Styles',
    CaptionTemplateCategory.activeWord => 'Active Word',
    CaptionTemplateCategory.boldHook => 'Bold Hook',
    CaptionTemplateCategory.pillCard => 'Pill BG',
    CaptionTemplateCategory.hindiIndic => 'Hindi & Indic',
    CaptionTemplateCategory.minimal => 'Minimal',
  };
}

/// Curated caption template with photo backdrop, animated sample cues,
/// preset styling, and bundled studio preview audio.
class CaptionTemplateItem extends Equatable {
  const CaptionTemplateItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.badgeLabel,
    required this.category,
    required this.sceneKind,
    required this.style,
    required this.sampleCues,
    required this.durationMs,
    required this.audioAssetPath,
    required this.languageCode,
    required this.density,
    required this.accentColor,
  });

  final String id;
  final String title;
  final String subtitle;
  final String badgeLabel;
  final CaptionTemplateCategory category;
  final MockSceneKind sceneKind;
  final CaptionStyleConfig style;
  final List<CaptionCue> sampleCues;
  final int durationMs;
  final String audioAssetPath;
  final String languageCode;
  final CaptionDensity density;
  final Color accentColor;

  CaptionProject toSampleProject() {
    return CaptionProject(
      id: 'tpl_proj_$id',
      title: '$title Sample',
      videoPath: 'sample/$id.mp4',
      durationMs: durationMs,
      width: 1080,
      height: 1920,
      languageCode: languageCode,
      density: density,
      modelId: languageCode == 'hi' ? 'small-q5_0' : 'base-q5_0',
      cues: sampleCues,
      style: style,
      lastEdited: DateTime.now(),
      sceneKind: sceneKind,
    );
  }

  @override
  List<Object?> get props => [
    id,
    title,
    subtitle,
    badgeLabel,
    category,
    sceneKind,
    style,
    sampleCues,
    durationMs,
    audioAssetPath,
    languageCode,
    density,
    accentColor,
  ];
}
