import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// Dark editor transparency checkerboard matching the video viewport backdrop.
class CheckerboardBackdrop extends StatelessWidget {
  const CheckerboardBackdrop({super.key, this.squareSize = 14});

  final double squareSize;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _CheckerboardPainter(squareSize: squareSize),
      child: const SizedBox.expand(),
    );
  }
}

class _CheckerboardPainter extends CustomPainter {
  const _CheckerboardPainter({required this.squareSize});
  final double squareSize;

  @override
  void paint(Canvas canvas, Size size) {
    final darkPaint = Paint()..color = AppColors.checkerDark;
    final lightPaint = Paint()..color = AppColors.checkerLight;

    canvas.drawRect(Offset.zero & size, darkPaint);

    final cols = (size.width / squareSize).ceil();
    final rows = (size.height / squareSize).ceil();

    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if ((r + c).isOdd) {
          canvas.drawRect(
            Rect.fromLTWH(
              c * squareSize,
              r * squareSize,
              squareSize,
              squareSize,
            ),
            lightPaint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CheckerboardPainter oldDelegate) =>
      oldDelegate.squareSize != squareSize;
}
