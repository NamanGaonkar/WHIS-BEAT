import 'dart:math';
import 'package:flutter/material.dart';
import '../theme/whis_theme.dart';

class ColorWheelDialog extends StatefulWidget {
  final Color initialColor;
  final WhisPalette palette;

  const ColorWheelDialog({
    super.key,
    required this.initialColor,
    required this.palette,
  });

  @override
  State<ColorWheelDialog> createState() => _ColorWheelDialogState();
}

class _ColorWheelDialogState extends State<ColorWheelDialog> {
  late HSVColor _hsv;

  static const _presets = [
    Color(0xFF3B82F6), // iOS Blue
    Color(0xFFFA2D48), // Apple Music Red
    Color(0xFF8B5CF6), // Violet
    Color(0xFF06B6D4), // Cyan
    Color(0xFFF59E0B), // Amber
    Color(0xFFEC4899), // Rose
    Color(0xFFE4E4E7), // Platinum
  ];

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.initialColor);
  }

  void _updateFromOffset(Offset localPos, double size) {
    final center = Offset(size / 2, size / 2);
    final dx = localPos.dx - center.dx;
    final dy = localPos.dy - center.dy;
    final radius = size / 2;
    final dist = sqrt(dx * dx + dy * dy).clamp(0.0, radius);
    var angle = atan2(dy, dx) * 180 / pi;
    if (angle < 0) angle += 360;

    setState(() {
      _hsv = _hsv.withHue(angle).withSaturation((dist / radius).clamp(0.0, 1.0));
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    const wheelSize = 210.0;
    final selected = _hsv.toColor();

    return AlertDialog(
      backgroundColor: p.popover,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: p.border),
      ),
      title: const Text('App Accent Color', style: TextStyle(fontWeight: FontWeight.w700)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onPanDown: (d) => _updateFromOffset(d.localPosition, wheelSize),
            onPanUpdate: (d) => _updateFromOffset(d.localPosition, wheelSize),
            child: SizedBox(
              width: wheelSize,
              height: wheelSize,
              child: CustomPaint(
                painter: _HsvWheelPainter(hsv: _hsv),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: selected,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white54, width: 1.5),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Slider(
                  min: 0.35,
                  max: 1.0,
                  value: _hsv.value.clamp(0.35, 1.0),
                  activeColor: selected,
                  onChanged: (v) => setState(() => _hsv = _hsv.withValue(v)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _presets.map((c) {
              return GestureDetector(
                onTap: () => setState(() => _hsv = HSVColor.fromColor(c)),
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: c,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected.toARGB32() == c.toARGB32()
                          ? Colors.white
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: selected),
          onPressed: () => Navigator.pop(context, selected),
          child: const Text('Apply', style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}

class _HsvWheelPainter extends CustomPainter {
  final HSVColor hsv;

  _HsvWheelPainter({required this.hsv});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final hueColors = [
      for (int i = 0; i <= 360; i += 30)
        HSVColor.fromAHSV(1, i.toDouble(), 1, hsv.value).toColor(),
    ];

    final sweepPaint = Paint()
      ..shader = SweepGradient(colors: hueColors).createShader(rect);
    canvas.drawCircle(center, radius, sweepPaint);

    final satPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          HSVColor.fromAHSV(1, 0, 0, hsv.value).toColor(),
          Colors.transparent,
        ],
      ).createShader(rect);
    canvas.drawCircle(center, radius, satPaint);

    // Thumb indicator
    final angle = hsv.hue * pi / 180;
    final dist = hsv.saturation * radius;
    final thumb = Offset(
      center.dx + cos(angle) * dist,
      center.dy + sin(angle) * dist,
    );
    canvas.drawCircle(
      thumb,
      8,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(covariant _HsvWheelPainter oldDelegate) => oldDelegate.hsv != hsv;
}
