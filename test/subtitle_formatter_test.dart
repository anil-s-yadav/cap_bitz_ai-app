import 'package:cap_bitz/core/utils/subtitle_formatter.dart';
import 'package:cap_bitz/domain/entities/caption_cue.dart';
import 'package:cap_bitz/domain/entities/caption_style_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SubtitleFormatter', () {
    final cues = [
      CaptionCue(
        id: 'c1',
        startMs: 500,
        endMs: 2500,
        text: 'Maan lijiye baarish',
        words: CaptionCue.estimateWordTimings(
          text: 'Maan lijiye baarish',
          startMs: 500,
          endMs: 2500,
        ),
      ),
    ];

    test('generates valid SRT timestamps and cues', () {
      final srt = SubtitleFormatter.toSrt(cues, uppercase: true);
      expect(srt, contains('00:00:00,500 --> 00:00:02,500'));
      expect(srt, contains('MAAN LIJIYE BAARISH'));
    });

    test('generates ASS with video dimensions and Devanagari font', () {
      final hindiCues = [
        CaptionCue(
          id: 'h1',
          startMs: 0,
          endMs: 2000,
          text: 'बारिश में सावधान रहें',
          words: CaptionCue.estimateWordTimings(
            text: 'बारिश में सावधान रहें',
            startMs: 0,
            endMs: 2000,
          ),
        ),
      ];

      final ass = SubtitleFormatter.toAss(
        cues: hindiCues,
        style: CaptionStyleConfig.forPreset(CaptionPreset.pillBackground),
        videoWidth: 1080,
        videoHeight: 1920,
      );

      expect(ass, contains('PlayResX: 1080'));
      expect(ass, contains('PlayResY: 1920'));
      expect(ass, contains('Noto Sans Devanagari'));
      expect(ass, contains(r'\t('));
    });

    test(
      'supports 10 px font, outside-safe-zone vertical margin, and custom outlineColor',
      () {
        final ass = SubtitleFormatter.toAss(
          cues: cues,
          style: const CaptionStyleConfig(
            preset: CaptionPreset.activeWordHighlight,
            fontSize: 10,
            verticalPosition: 0.96,
            hasOutline: true,
            outlineColor: Color(0xFFFF0000),
          ),
          videoWidth: 1080,
          videoHeight: 1920,
        );

        // Red (#FF0000) in ASS ABGR hex is &H000000FF; Fontsize 10 * (1920/720) = 27.
        expect(ass, contains(',27,'));
        expect(ass, contains('&H000000FF'));
      },
    );
  });
}
