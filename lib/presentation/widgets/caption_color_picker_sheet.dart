import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

/// Full-spectrum HSV bottom sheet color picker for Text, Highlight, and Outline.
class CaptionColorPickerSheet extends StatefulWidget {
  const CaptionColorPickerSheet({
    super.key,
    required this.title,
    required this.initialColor,
  });

  final String title;
  final Color initialColor;

  static Future<Color?> show(
    BuildContext context, {
    required String title,
    required Color initialColor,
  }) {
    return showModalBottomSheet<Color>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bottomSheet,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) =>
          CaptionColorPickerSheet(title: title, initialColor: initialColor),
    );
  }

  @override
  State<CaptionColorPickerSheet> createState() =>
      _CaptionColorPickerSheetState();
}

class _CaptionColorPickerSheetState extends State<CaptionColorPickerSheet> {
  static const List<Color> _presetColors = [
    Colors.white,
    Colors.black,
    AppColors.goldBright,
    AppColors.emeraldBright,
    AppColors.redBright,
    Color(0xFF38BDF8),
    Color(0xFF9EFF6E),
    Color(0xFFA855F7),
    Color(0xFFFF8A3D),
    Color(0xFFF43F5E),
  ];

  late HSVColor _hsv;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.initialColor);
  }

  Color get _currentColor => _hsv.toColor();

  String get _hexLabel {
    final rgb = _currentColor.toARGB32() & 0x00FFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  void _updateSv(Offset localPos, Size boxSize) {
    final s = (localPos.dx / boxSize.width).clamp(0.0, 1.0);
    final v = 1.0 - (localPos.dy / boxSize.height).clamp(0.0, 1.0);
    setState(() {
      _hsv = _hsv.withSaturation(s).withValue(v);
    });
  }

  void _updateHue(double dx, double barWidth) {
    final hue = ((dx / barWidth).clamp(0.0, 1.0) * 360.0).clamp(0.0, 359.9);
    setState(() {
      _hsv = _hsv.withHue(hue);
    });
  }

  @override
  Widget build(BuildContext context) {
    final selected = _currentColor;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: selected,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.8),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.title, style: AppTextStyles.sheetTitle),
                      Text(
                        _hexLabel,
                        style: AppTextStyles.tabularTimestamp.copyWith(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: AppColors.iconMuted),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final svSize = Size(constraints.maxWidth, 150);
                final thumbX = _hsv.saturation * svSize.width;
                final thumbY = (1.0 - _hsv.value) * svSize.height;
                return GestureDetector(
                  onTapDown: (d) => _updateSv(d.localPosition, svSize),
                  onPanUpdate: (d) => _updateSv(d.localPosition, svSize),
                  child: SizedBox(
                    height: svSize.height,
                    width: svSize.width,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Stack(
                        children: [
                          CustomPaint(
                            size: svSize,
                            painter: _SvPalettePainter(hue: _hsv.hue),
                          ),
                          Positioned(
                            left: (thumbX - 10).clamp(0.0, svSize.width - 20),
                            top: (thumbY - 10).clamp(0.0, svSize.height - 20),
                            child: Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                color: selected,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2.2,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black54,
                                    blurRadius: 4,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final barWidth = constraints.maxWidth;
                final thumbX = (_hsv.hue / 360.0) * barWidth;
                return GestureDetector(
                  onTapDown: (d) => _updateHue(d.localPosition.dx, barWidth),
                  onHorizontalDragUpdate: (d) =>
                      _updateHue(d.localPosition.dx, barWidth),
                  child: SizedBox(
                    height: 26,
                    width: barWidth,
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        Container(
                          height: 16,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            gradient: const LinearGradient(
                              colors: [
                                Color(0xFFFF0000),
                                Color(0xFFFFFF00),
                                Color(0xFF00FF00),
                                Color(0xFF00FFFF),
                                Color(0xFF0000FF),
                                Color(0xFFFF00FF),
                                Color(0xFFFF0000),
                              ],
                            ),
                            border: Border.all(color: AppColors.border),
                          ),
                        ),
                        Positioned(
                          left: (thumbX - 11).clamp(0.0, barWidth - 22),
                          child: Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: HSVColor.fromAHSV(
                                1,
                                _hsv.hue,
                                1,
                                1,
                              ).toColor(),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: const [
                                BoxShadow(color: Colors.black54, blurRadius: 4),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              children: [
                for (final color in _presetColors)
                  GestureDetector(
                    onTap: () =>
                        setState(() => _hsv = HSVColor.fromColor(color)),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected.toARGB32() == color.toARGB32()
                              ? AppColors.emeraldBright
                              : AppColors.border,
                          width: selected.toARGB32() == color.toARGB32()
                              ? 2.4
                              : 1.2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textPrimary,
                      side: const BorderSide(color: AppColors.border),
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(selected),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.emerald,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Apply Color',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SvPalettePainter extends CustomPainter {
  const _SvPalettePainter({required this.hue});

  final double hue;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final hueColor = HSVColor.fromAHSV(1.0, hue, 1.0, 1.0).toColor();

    final saturationGradient = LinearGradient(colors: [Colors.white, hueColor]);
    canvas.drawRect(
      rect,
      Paint()..shader = saturationGradient.createShader(rect),
    );

    const valueGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Colors.transparent, Colors.black],
    );
    canvas.drawRect(rect, Paint()..shader = valueGradient.createShader(rect));
  }

  @override
  bool shouldRepaint(_SvPalettePainter oldDelegate) => oldDelegate.hue != hue;
}
