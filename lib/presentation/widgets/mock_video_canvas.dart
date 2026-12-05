import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../domain/entities/caption_project.dart';

/// Renders stylized mock video artwork & subtle motion synced to [positionMs].
class MockVideoCanvas extends StatelessWidget {
  const MockVideoCanvas({
    super.key,
    required this.sceneKind,
    this.positionMs = 0,
    this.headlineBanner,
    this.showWatermark = true,
    this.compact = false,
  });

  final MockSceneKind sceneKind;
  final int positionMs;
  final String? headlineBanner;
  final bool showWatermark;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final phase = (positionMs % 6000) / 6000.0;
    final colors = _scenePalette(sceneKind);

    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: colors,
              ),
            ),
          ),
          CustomPaint(
            painter: _SceneMotionPainter(
              sceneKind: sceneKind,
              phase: phase,
              compact: compact,
            ),
          ),
          Image.network(
            _sceneImageUrl(sceneKind),
            fit: BoxFit.cover,
            cacheWidth: compact ? 320 : 540,
            filterQuality: FilterQuality.medium,
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded || frame != null) {
                return child;
              }
              return const SizedBox.shrink();
            },
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
          if (headlineBanner != null && !compact)
            Positioned(
              top: 26,
              left: 16,
              right: 16,
              child: Text(
                headlineBanner!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                  color: AppColors.goldBright,
                  shadows: const [
                    Shadow(
                      color: Colors.black,
                      offset: Offset(0, 2),
                      blurRadius: 6,
                    ),
                  ],
                ),
              ),
            ),
          if (showWatermark && !compact)
            Positioned(
              top: 108,
              right: 14,
              child: Opacity(
                opacity: 0.72,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: const Icon(
                        Icons.closed_caption_rounded,
                        size: 13,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Text(
                      'CapBitz',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _sceneImageUrl(MockSceneKind kind) => switch (kind) {
    MockSceneKind.stormyPowerline =>
      'https://images.unsplash.com/photo-1519681393784-d120267933ba?auto=format&fit=crop&w=540&q=80',
    MockSceneKind.techPodcast =>
      'https://images.unsplash.com/photo-1590602847861-f357a9332bbc?auto=format&fit=crop&w=540&q=80',
    MockSceneKind.streetVlog =>
      'https://images.unsplash.com/photo-1514565131-fce0801e5785?auto=format&fit=crop&w=540&q=80',
    MockSceneKind.productLaunch =>
      'https://images.unsplash.com/photo-1536440136628-849c177e76a1?auto=format&fit=crop&w=540&q=80',
    MockSceneKind.hindiMotivation =>
      'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&w=540&q=80',
    MockSceneKind.cookingReel =>
      'https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=540&q=80',
  };

  List<Color> _scenePalette(MockSceneKind kind) => switch (kind) {
    MockSceneKind.stormyPowerline => const [
      Color(0xFF143029),
      Color(0xFF1E4C3E),
      Color(0xFF131D22),
    ],
    MockSceneKind.techPodcast => const [
      Color(0xFF2D161F),
      Color(0xFF45202D),
      Color(0xFF191B24),
    ],
    MockSceneKind.streetVlog => const [
      Color(0xFF342710),
      Color(0xFF4B3716),
      Color(0xFF1A1C26),
    ],
    MockSceneKind.productLaunch => const [
      Color(0xFF163829),
      Color(0xFF21563E),
      Color(0xFF161D24),
    ],
    MockSceneKind.hindiMotivation => const [
      Color(0xFF3E1922),
      Color(0xFF4E3317),
      Color(0xFF1A1B25),
    ],
    MockSceneKind.cookingReel => const [
      Color(0xFF3D2712),
      Color(0xFF391F27),
      Color(0xFF191B23),
    ],
  };
}

class _SceneMotionPainter extends CustomPainter {
  const _SceneMotionPainter({
    required this.sceneKind,
    required this.phase,
    required this.compact,
  });

  final MockSceneKind sceneKind;
  final double phase;
  final bool compact;

  @override
  void paint(Canvas canvas, Size size) {
    final accentPaint = Paint()
      ..style = PaintingStyle.fill
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26);

    final pulse = 0.5 + 0.5 * math.sin(phase * math.pi * 2);

    switch (sceneKind) {
      case MockSceneKind.stormyPowerline:
        // Utility pole silhouette & glowing electric gold arc
        final polePaint = Paint()
          ..color = const Color(0xFF253A44)
          ..strokeWidth = compact ? 5 : 10;
        canvas.drawLine(
          Offset(size.width * 0.24, size.height * 0.08),
          Offset(size.width * 0.22, size.height * 0.92),
          polePaint,
        );
        final wirePaint = Paint()
          ..color = const Color(0xFF162028)
          ..strokeWidth = compact ? 1.5 : 3
          ..style = PaintingStyle.stroke;
        final wirePath = Path()
          ..moveTo(size.width * 0.24, size.height * 0.16)
          ..quadraticBezierTo(
            size.width * 0.48,
            size.height * (0.48 + pulse * 0.05),
            size.width * 0.68,
            size.height * 0.72,
          );
        canvas.drawPath(wirePath, wirePaint);

        accentPaint.color = AppColors.goldBright.withValues(
          alpha: 0.24 + pulse * 0.16,
        );
        canvas.drawCircle(
          Offset(size.width * 0.67, size.height * 0.73),
          compact ? 24 : 52,
          accentPaint,
        );

        // Diagonal rain streaks
        final rainPaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.08)
          ..strokeWidth = 1;
        final count = compact ? 8 : 18;
        for (var i = 0; i < count; i++) {
          final x = ((i * 37 + phase * 120) % size.width);
          final y = ((i * 59 + phase * 260) % size.height);
          canvas.drawLine(Offset(x, y), Offset(x - 6, y + 18), rainPaint);
        }

      case MockSceneKind.techPodcast:
        accentPaint.color = AppColors.red.withValues(
          alpha: 0.24 + pulse * 0.12,
        );
        canvas.drawCircle(
          Offset(size.width * 0.25, size.height * 0.35),
          compact ? 30 : 75,
          accentPaint,
        );
        accentPaint.color = AppColors.emeraldBright.withValues(alpha: 0.20);
        canvas.drawCircle(
          Offset(size.width * 0.78, size.height * 0.55),
          compact ? 25 : 65,
          accentPaint,
        );
        // Subtle audio waveform bars
        final barPaint = Paint()
          ..color = AppColors.emeraldBright.withValues(alpha: 0.32)
          ..strokeCap = StrokeCap.round
          ..strokeWidth = compact ? 2 : 3.5;
        final bars = compact ? 10 : 18;
        for (var i = 0; i < bars; i++) {
          final x = size.width * 0.18 + i * (size.width * 0.64 / bars);
          final h =
              (compact ? 8 : 22) *
              (0.35 + 0.65 * math.sin(phase * math.pi * 4 + i * 0.7).abs());
          final cy = size.height * 0.55;
          canvas.drawLine(Offset(x, cy - h), Offset(x, cy + h), barPaint);
        }

      case MockSceneKind.streetVlog:
      case MockSceneKind.hindiMotivation:
      case MockSceneKind.cookingReel:
      case MockSceneKind.productLaunch:
        accentPaint.color =
            (sceneKind == MockSceneKind.productLaunch
                    ? AppColors.emeraldBright
                    : AppColors.gold)
                .withValues(alpha: 0.22 + pulse * 0.10);
        canvas.drawCircle(
          Offset(size.width * (0.3 + pulse * 0.12), size.height * 0.38),
          compact ? 28 : 72,
          accentPaint,
        );
        accentPaint.color = AppColors.red.withValues(alpha: 0.18);
        canvas.drawCircle(
          Offset(size.width * 0.72, size.height * 0.64),
          compact ? 24 : 58,
          accentPaint,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _SceneMotionPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.sceneKind != sceneKind;
}
