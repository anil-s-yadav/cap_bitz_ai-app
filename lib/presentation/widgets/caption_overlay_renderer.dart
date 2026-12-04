import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../domain/entities/caption_cue.dart';
import '../../domain/entities/caption_style_config.dart';

/// Renders live caption overlays synced to [positionMs] and [style], matching
/// all four CapBitz presets & customizable parameters.
class CaptionOverlayRenderer extends StatelessWidget {
  const CaptionOverlayRenderer({
    super.key,
    required this.cue,
    required this.positionMs,
    required this.style,
    this.showSafeZoneGuides = false,
    this.scaleFactor = 1.0,
  });

  final CaptionCue? cue;
  final int positionMs;
  final CaptionStyleConfig style;
  final bool showSafeZoneGuides;
  final double scaleFactor;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final topOffset = (style.verticalPosition * height) - 24;

        return Stack(
          fit: StackFit.expand,
          children: [
            if (showSafeZoneGuides) ...[
              _SafeZoneGuideLine(y: height * 0.14, label: 'Top Safe Zone'),
              _SafeZoneGuideLine(y: height * 0.84, label: 'Reels Safe Zone'),
            ],
            if (cue != null)
              Positioned(
                left: 14 * scaleFactor,
                right: 14 * scaleFactor,
                top: topOffset.clamp(12.0, (height - 48).clamp(12.0, height)),
                child: Center(child: _buildStyledCue(cue!)),
              ),
          ],
        );
      },
    );
  }

  Widget _buildStyledCue(CaptionCue activeCue) {
    final fontSize = (style.fontSize * scaleFactor).clamp(10.0, 44.0);
    final isPill =
        style.preset == CaptionPreset.pillBackground ||
        style.backgroundOpacity > 0.05;

    final Widget content = _shouldHighlightWords
        ? _buildWordHighlightedText(activeCue, fontSize)
        : _buildUniformText(activeCue.text, fontSize);

    if (!isPill) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: 6 * scaleFactor),
        child: content,
      );
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 12 * scaleFactor,
        vertical: 6 * scaleFactor,
      ),
      decoration: BoxDecoration(
        color: const Color(
          0xFF0A0B0E,
        ).withValues(alpha: style.backgroundOpacity.clamp(0.15, 0.95)),
        borderRadius: BorderRadius.circular(10 * scaleFactor),
        boxShadow: style.hasShadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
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

  Widget _buildUniformText(String rawText, double fontSize) {
    final displayText = style.isUppercase ? rawText.toUpperCase() : rawText;
    final shadows = _textShadows(fontSize);

    if (style.hasOutline) {
      return Stack(
        children: [
          Text(
            displayText,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              height: 1.22,
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = (fontSize * 0.16).clamp(2.0, 5.0)
                ..color = Colors.black,
            ),
          ),
          Text(
            displayText,
            textAlign: TextAlign.center,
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
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        height: 1.22,
        color: style.textColor,
        shadows: shadows,
      ),
    );
  }

  Widget _buildWordHighlightedText(CaptionCue activeCue, double fontSize) {
    final words = activeCue.words;
    if (words.isEmpty) {
      return _buildUniformText(activeCue.text, fontSize);
    }

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 5 * scaleFactor,
      runSpacing: 2 * scaleFactor,
      children: [
        for (final word in words)
          _AnimatedWordSpan(
            text: style.isUppercase ? word.word.toUpperCase() : word.word,
            isActive: positionMs >= word.startMs && positionMs <= word.endMs,
            fontSize: fontSize,
            baseColor: style.textColor,
            highlightColor: style.highlightColor,
            hasOutline: style.hasOutline,
            shadows: _textShadows(fontSize),
            popScale: style.preset == CaptionPreset.activeWordHighlight
                ? 1.08
                : 1.02,
          ),
      ],
    );
  }

  List<Shadow> _textShadows(double fontSize) {
    if (!style.hasShadow) return const [];
    return [
      Shadow(
        color: Colors.black.withValues(alpha: 0.85),
        offset: const Offset(0, 2),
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
    required this.hasOutline,
    required this.shadows,
    required this.popScale,
  });

  final String text;
  final bool isActive;
  final double fontSize;
  final Color baseColor;
  final Color highlightColor;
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
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: weight,
                    height: 1.2,
                    foreground: Paint()
                      ..style = PaintingStyle.stroke
                      ..strokeWidth = (fontSize * 0.15).clamp(1.8, 4.5)
                      ..color = Colors.black,
                  ),
                ),
                Text(
                  text,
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
