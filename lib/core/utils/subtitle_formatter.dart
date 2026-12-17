import 'package:flutter/material.dart';
import '../../domain/entities/caption_cue.dart';
import '../../domain/entities/caption_style_config.dart';
import 'duration_formatter.dart';

/// Generates standard `.srt` and styled `.ass` subtitle files from caption cues.
abstract final class SubtitleFormatter {
  /// Generates an industry-standard UTF-8 `.srt` document.
  static String toSrt(List<CaptionCue> cues, {bool uppercase = false}) {
    final buffer = StringBuffer();
    for (var i = 0; i < cues.length; i++) {
      final cue = cues[i];
      final text = uppercase ? cue.text.toUpperCase() : cue.text;
      buffer.writeln(i + 1);
      buffer.writeln(
        '${DurationFormatter.formatSrt(cue.startMs)} --> ${DurationFormatter.formatSrt(cue.endMs)}',
      );
      buffer.writeln(text.trim());
      buffer.writeln();
    }
    return buffer.toString();
  }

  /// Generates an `.ass` (Advanced SubStation Alpha) script calibrated to
  /// [videoWidth] x [videoHeight] with Indic font support and word-level timing tags.
  static String toAss({
    required List<CaptionCue> cues,
    required CaptionStyleConfig style,
    required int videoWidth,
    required int videoHeight,
  }) {
    final fontName = _selectAssFontForCues(cues);
    final scaledFontSize = (style.fontSize * (videoHeight / 720)).round().clamp(
      14,
      120,
    );
    final marginV = ((1.0 - style.verticalPosition) * videoHeight)
        .round()
        .clamp(8, videoHeight - 16);
    final primaryAss = _colorToAss(style.textColor);
    final secondaryAss = _colorToAss(style.highlightColor);
    final outlineAss = style.hasOutline
        ? _colorToAss(style.outlineColor)
        : '&HFF000000';
    final backAlpha = style.preset == CaptionPreset.pillBackground
        ? ((1.0 - style.backgroundOpacity) * 255).round().clamp(0, 255)
        : 160;
    final backAss = _colorToAss(
      const Color(0xFF0A0B0E),
      overrideAlpha: backAlpha,
    );
    final borderStyle = style.preset == CaptionPreset.pillBackground ? 3 : 1;
    final outlineWidth = style.hasOutline
        ? (style.preset == CaptionPreset.boldPopIn ? 4 : 2)
        : 0;
    final shadowDepth = style.hasShadow ? 2 : 0;

    final buffer = StringBuffer()
      ..writeln('[Script Info]')
      ..writeln('Title: CapBitz Export')
      ..writeln('ScriptType: v4.00+')
      ..writeln('PlayResX: $videoWidth')
      ..writeln('PlayResY: $videoHeight')
      ..writeln('WrapStyle: 0')
      ..writeln('ScaledBorderAndShadow: yes')
      ..writeln()
      ..writeln('[V4+ Styles]')
      ..writeln(
        'Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, '
        'OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, '
        'ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, '
        'Alignment, MarginL, MarginR, MarginV, Encoding',
      )
      ..writeln(
        'Style: Default,$fontName,$scaledFontSize,$primaryAss,$secondaryAss,'
        '$outlineAss,$backAss,-1,0,0,0,100,100,0,0,$borderStyle,'
        '$outlineWidth,$shadowDepth,2,40,40,$marginV,1',
      )
      ..writeln()
      ..writeln('[Events]')
      ..writeln(
        'Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text',
      );

    final highlightHex = _colorToAssBgr(style.highlightColor);
    final primaryHex = _colorToAssBgr(style.textColor);

    for (final cue in cues) {
      final start = DurationFormatter.formatAss(cue.startMs);
      final end = DurationFormatter.formatAss(cue.endMs);
      final lineText = _buildAssCueText(
        cue: cue,
        style: style,
        highlightHex: highlightHex,
        primaryHex: primaryHex,
      );
      buffer.writeln('Dialogue: 0,$start,$end,Default,,0,0,0,,$lineText');
    }
    return buffer.toString();
  }

  static String _buildAssCueText({
    required CaptionCue cue,
    required CaptionStyleConfig style,
    required String highlightHex,
    required String primaryHex,
  }) {
    final usesWordHighlight =
        style.preset == CaptionPreset.activeWordHighlight ||
        style.preset == CaptionPreset.pillBackground;

    if (!usesWordHighlight || cue.words.isEmpty) {
      final raw = style.isUppercase ? cue.text.toUpperCase() : cue.text;
      return _escapeAss(raw);
    }

    final buffer = StringBuffer();
    for (var i = 0; i < cue.words.length; i++) {
      final word = cue.words[i];
      final text = style.isUppercase ? word.word.toUpperCase() : word.word;
      final relStart = (word.startMs - cue.startMs).clamp(0, 600000);
      final relEnd = (word.endMs - cue.startMs).clamp(relStart + 50, 600000);
      buffer.write(
        '{\\t($relStart,$relStart,\\1c$highlightHex)'
        '\\t($relEnd,$relEnd,\\1c$primaryHex)}${_escapeAss(text)}',
      );
      if (i < cue.words.length - 1) {
        buffer.write(' ');
      }
    }
    return buffer.toString();
  }

  static String _selectAssFontForCues(List<CaptionCue> cues) {
    final allText = cues.map((c) => c.text).join();
    if (RegExp(r'[\u0900-\u097F]').hasMatch(allText)) {
      return 'Noto Sans Devanagari';
    }
    if (RegExp(r'[\u0980-\u09FF]').hasMatch(allText)) {
      return 'Noto Sans Bengali';
    }
    if (RegExp(r'[\u0A80-\u0AFF]').hasMatch(allText)) {
      return 'Noto Sans Gujarati';
    }
    if (RegExp(r'[\u0B80-\u0BFF]').hasMatch(allText)) {
      return 'Noto Sans Tamil';
    }
    if (RegExp(r'[\u0C00-\u0C7F]').hasMatch(allText)) {
      return 'Noto Sans Telugu';
    }
    return 'Noto Sans';
  }

  static String _escapeAss(String input) => input
      .replaceAll('{', r'\{')
      .replaceAll('}', r'\}')
      .replaceAll('\n', r'\N');

  static String _colorToAss(Color color, {int? overrideAlpha}) {
    final a = overrideAlpha ?? (255 - (color.a * 255).round()).clamp(0, 255);
    final b = (color.b * 255).round().clamp(0, 255);
    final g = (color.g * 255).round().clamp(0, 255);
    final r = (color.r * 255).round().clamp(0, 255);
    return '&H${a.toRadixString(16).padLeft(2, '0').toUpperCase()}'
        '${b.toRadixString(16).padLeft(2, '0').toUpperCase()}'
        '${g.toRadixString(16).padLeft(2, '0').toUpperCase()}'
        '${r.toRadixString(16).padLeft(2, '0').toUpperCase()}';
  }

  static String _colorToAssBgr(Color color) {
    final b = (color.b * 255).round().clamp(0, 255);
    final g = (color.g * 255).round().clamp(0, 255);
    final r = (color.r * 255).round().clamp(0, 255);
    return '&H${b.toRadixString(16).padLeft(2, '0').toUpperCase()}'
        '${g.toRadixString(16).padLeft(2, '0').toUpperCase()}'
        '${r.toRadixString(16).padLeft(2, '0').toUpperCase()}&';
  }
}
