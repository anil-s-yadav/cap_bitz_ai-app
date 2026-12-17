import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

enum CaptionPreset {
  activeWordHighlight,
  boldPopIn,
  pillBackground,
  minimalClassic,
}

enum CaptionDensity { shortFormReels, standardSubtitles }

extension CaptionPresetInfo on CaptionPreset {
  String get displayName => switch (this) {
    CaptionPreset.activeWordHighlight => 'Active Word',
    CaptionPreset.boldPopIn => 'Bold Pop-In',
    CaptionPreset.pillBackground => 'Pill BG',
    CaptionPreset.minimalClassic => 'Minimal Classic',
  };

  String get subtitle => switch (this) {
    CaptionPreset.activeWordHighlight => 'Reels / CapCut word highlight',
    CaptionPreset.boldPopIn => 'Punchy uppercase bold stroke',
    CaptionPreset.pillBackground => 'Clean dark rounded pill',
    CaptionPreset.minimalClassic => 'Bottom subtitles with shadow',
  };
}

extension CaptionDensityInfo on CaptionDensity {
  String get displayName => switch (this) {
    CaptionDensity.shortFormReels => 'Short-Form / Reels (1–3 words)',
    CaptionDensity.standardSubtitles => 'Standard Subtitles (Full lines)',
  };

  String get shortLabel => switch (this) {
    CaptionDensity.shortFormReels => 'Short-Form (1–3 words)',
    CaptionDensity.standardSubtitles => 'Standard Lines',
  };
}

/// Complete visual configuration for caption overlay & ASS burn-in.
class CaptionStyleConfig extends Equatable {
  const CaptionStyleConfig({
    this.preset = CaptionPreset.pillBackground,
    this.fontSize = 22.0,
    this.textColor = Colors.white,
    this.highlightColor = AppColors.goldBright,
    this.outlineColor = Colors.black,
    this.hasOutline = true,
    this.hasShadow = true,
    this.backgroundOpacity = 0.78,
    this.isUppercase = false,
    this.verticalPosition = 0.74,
  });

  final CaptionPreset preset;
  final double fontSize;
  final Color textColor;
  final Color highlightColor;
  final Color outlineColor;
  final bool hasOutline;
  final bool hasShadow;
  final double backgroundOpacity;
  final bool isUppercase;

  /// Normalized vertical position: `0.04` (top edge) to `0.96` (bottom edge).
  final double verticalPosition;

  factory CaptionStyleConfig.forPreset(CaptionPreset preset) {
    return switch (preset) {
      CaptionPreset.activeWordHighlight => const CaptionStyleConfig(
        preset: CaptionPreset.activeWordHighlight,
        fontSize: 25,
        textColor: Colors.white,
        highlightColor: AppColors.goldBright,
        hasOutline: true,
        hasShadow: true,
        backgroundOpacity: 0.0,
        isUppercase: true,
        verticalPosition: 0.72,
      ),
      CaptionPreset.boldPopIn => const CaptionStyleConfig(
        preset: CaptionPreset.boldPopIn,
        fontSize: 27,
        textColor: AppColors.gold,
        highlightColor: AppColors.emeraldBright,
        hasOutline: true,
        hasShadow: true,
        backgroundOpacity: 0.0,
        isUppercase: true,
        verticalPosition: 0.22,
      ),
      CaptionPreset.pillBackground => const CaptionStyleConfig(
        preset: CaptionPreset.pillBackground,
        fontSize: 21,
        textColor: Colors.white,
        highlightColor: AppColors.emeraldBright,
        hasOutline: false,
        hasShadow: true,
        backgroundOpacity: 0.80,
        isUppercase: false,
        verticalPosition: 0.34,
      ),
      CaptionPreset.minimalClassic => const CaptionStyleConfig(
        preset: CaptionPreset.minimalClassic,
        fontSize: 19,
        textColor: Colors.white,
        highlightColor: AppColors.gold,
        hasOutline: false,
        hasShadow: true,
        backgroundOpacity: 0.0,
        isUppercase: false,
        verticalPosition: 0.83,
      ),
    };
  }

  CaptionStyleConfig copyWith({
    CaptionPreset? preset,
    double? fontSize,
    Color? textColor,
    Color? highlightColor,
    Color? outlineColor,
    bool? hasOutline,
    bool? hasShadow,
    double? backgroundOpacity,
    bool? isUppercase,
    double? verticalPosition,
  }) {
    return CaptionStyleConfig(
      preset: preset ?? this.preset,
      fontSize: fontSize ?? this.fontSize,
      textColor: textColor ?? this.textColor,
      highlightColor: highlightColor ?? this.highlightColor,
      outlineColor: outlineColor ?? this.outlineColor,
      hasOutline: hasOutline ?? this.hasOutline,
      hasShadow: hasShadow ?? this.hasShadow,
      backgroundOpacity: backgroundOpacity ?? this.backgroundOpacity,
      isUppercase: isUppercase ?? this.isUppercase,
      verticalPosition: verticalPosition ?? this.verticalPosition,
    );
  }

  @override
  List<Object?> get props => [
    preset,
    fontSize,
    textColor,
    highlightColor,
    outlineColor,
    hasOutline,
    hasShadow,
    backgroundOpacity,
    isUppercase,
    verticalPosition,
  ];
}
