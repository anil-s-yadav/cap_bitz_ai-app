import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../domain/entities/caption_cue.dart';
import '../../domain/entities/caption_style_config.dart';

/// Renders live caption overlays synced to [positionMs] and [style], matching
/// all four CapBitz presets & customizable parameters.
///
/// When [scaleFactor] is omitted, scales proportionally to the rendered video
/// viewport (`shortestSide / 320.0`) so small and expanded previews match 1:1.
class CaptionOverlayRenderer extends StatelessWidget {
  const CaptionOverlayRenderer({
    super.key,
    required this.cue,
    required this.positionMs,
    required this.style,
    this.showSafeZoneGuides = false,
    this.scaleFactor,
  });

  final CaptionCue? cue;
  final int positionMs;
  final CaptionStyleConfig style;
  final bool showSafeZoneGuides;
  final double? scaleFactor;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final shortestSide = math.min(width, height);
        final effectiveScale =
            scaleFactor ?? (shortestSide / 320.0).clamp(0.32, 2.5);
        final verticalAlignY = (style.verticalPosition * 2 - 1).clamp(
          -1.0,
          1.0,
        );

        return Stack(
          fit: StackFit.expand,
          children: [
            if (showSafeZoneGuides) ...[
              _SafeZoneGuideLine(y: height * 0.14, label: 'Top Safe Zone'),
              _SafeZoneGuideLine(y: height * 0.84, label: 'Reels Safe Zone'),
            ],
            if (cue != null)
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    14 * effectiveScale,
                    3 * effectiveScale,
                    14 * effectiveScale,
                    3 * effectiveScale,
                  ),
                  child: Align(
                    alignment: Alignment(0, verticalAlignY),
                    child: _buildStyledCue(cue!, effectiveScale),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildStyledCue(CaptionCue activeCue, double effectiveScale) {
    final fontSize = (style.fontSize * effectiveScale).clamp(4.0, 72.0);
    final isPill =
        style.preset == CaptionPreset.pillBackground ||
        style.backgroundOpacity > 0.05;

    final Widget content = _shouldHighlightWords
        ? _buildWordHighlightedText(activeCue, fontSize, effectiveScale)
        : _buildUniformText(activeCue.text, fontSize, effectiveScale);

    if (!isPill) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: 6 * effectiveScale),
        child: content,
      );
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 12 * effectiveScale,
        vertical: 6 * effectiveScale,
      ),
      decoration: BoxDecoration(
        color: const Color(
          0xFF0A0B0E,
        ).withValues(alpha: style.backgroundOpacity.clamp(0.15, 0.95)),
        borderRadius: BorderRadius.circular(10 * effectiveScale),
        boxShadow: style.hasShadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 10 * effectiveScale,
                  offset: Offset(0, 3 * effectiveScale),
                ),
              ]
            : null,
      ),
      child: content,
    );
  }

  bool get _shouldHighlightWords =>
      style.preset == CaptionPreset.activeWordHighlight ||
      style.preset == CaptionPreset.pillBackground;

  Widget _buildUniformText(
    String rawText,
    double fontSize,
    double effectiveScale,
  ) {
    final displayText = style.isUppercase ? rawText.toUpperCase() : rawText;
    final shadows = _textShadows(fontSize, effectiveScale);

    if (style.hasOutline) {
      return Stack(
        children: [
          Text(
            displayText,
            textAlign: TextAlign.center,
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              height: 1.22,
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = (fontSize * 0.16).clamp(0.8, 5.5)
                ..color = style.outlineColor,
            ),
          ),
          Text(
            displayText,
            textAlign: TextAlign.center,
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              height: 1.22,
              color: style.textColor,
              shadows: shadows,
            ),
          ),
        ],
      );
    }

    return Text(
      displayText,
      textAlign: TextAlign.center,
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        height: 1.22,
        color: style.textColor,
        shadows: shadows,
      ),
    );
  }

  Widget _buildWordHighlightedText(
    CaptionCue activeCue,
    double fontSize,
    double effectiveScale,
  ) {
    final words = activeCue.words;
    if (words.isEmpty) {
      return _buildUniformText(activeCue.text, fontSize, effectiveScale);
    }

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 5 * effectiveScale,
      runSpacing: 2 * effectiveScale,
      children: [
        for (final word in words)
          _AnimatedWordSpan(
            text: style.isUppercase ? word.word.toUpperCase() : word.word,
            isActive: positionMs >= word.startMs && positionMs <= word.endMs,
            fontSize: fontSize,
            baseColor: style.textColor,
            highlightColor: style.highlightColor,
            outlineColor: style.outlineColor,
            hasOutline: style.hasOutline,
            shadows: _textShadows(fontSize, effectiveScale),
            popScale: style.preset == CaptionPreset.activeWordHighlight
                ? 1.08
                : 1.02,
          ),
      ],
    );
  }

  List<Shadow> _textShadows(double fontSize, double effectiveScale) {
    if (!style.hasShadow) return const [];
    return [
      Shadow(
        color: Colors.black.withValues(alpha: 0.85),
        offset: Offset(0, 2 * effectiveScale),
        blurRadius: fontSize * 0.25,
      ),
    ];
  }
}

class _AnimatedWordSpan extends StatelessWidget {
  const _AnimatedWordSpan({
    required this.text,
    required this.isActive,
    required this.fontSize,
    required this.baseColor,
    required this.highlightColor,
    required this.outlineColor,
    required this.hasOutline,
    required this.shadows,
    required this.popScale,
  });

  final String text;
  final bool isActive;
  final double fontSize;
  final Color baseColor;
  final Color highlightColor;
  final Color outlineColor;
  final bool hasOutline;
  final List<Shadow> shadows;
  final double popScale;

  @override
  Widget build(BuildContext context) {
    final color = isActive ? highlightColor : baseColor;
    final weight = isActive ? FontWeight.w800 : FontWeight.w700;

    return AnimatedScale(
      scale: isActive ? popScale : 1.0,
      duration: const Duration(milliseconds: 90),
      child: hasOutline
          ? Stack(
              children: [
                Text(
                  text,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: weight,
                    height: 1.2,
                    foreground: Paint()
                      ..style = PaintingStyle.stroke
                      ..strokeWidth = (fontSize * 0.15).clamp(0.8, 5.0)
                      ..color = outlineColor,
                  ),
                ),
                Text(
                  text,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: weight,
                    height: 1.2,
                    color: color,
                    shadows: shadows,
                  ),
                ),
              ],
            )
          : Text(
              text,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: weight,
                height: 1.2,
                color: color,
                shadows: shadows,
              ),
            ),
    );
  }
}

class _SafeZoneGuideLine extends StatelessWidget {
  const _SafeZoneGuideLine({required this.y, required this.label});

  final double y;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      top: y,
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 1,
              color: AppColors.goldBright.withValues(alpha: 0.45),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.goldBright.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: AppColors.goldBright,
              ),
            ),
          ),
          Expanded(
            child: Container(
              height: 1,
              color: AppColors.goldBright.withValues(alpha: 0.45),
            ),
          ),
        ],
      ),
    );
  }
}
