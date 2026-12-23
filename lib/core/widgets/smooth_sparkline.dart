import 'package:flutter/material.dart';

class SmoothSparkline extends StatelessWidget {
  const SmoothSparkline({
    super.key,
    required this.values,
    required this.color,
    this.strokeWidth = 1.6,
  });

  final List<int> values;
  final Color color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _SmoothSparklinePainter(
      values: values,
      color: color,
      strokeWidth: strokeWidth,
    ),
    child: const SizedBox.expand(),
  );
}

class _SmoothSparklinePainter extends CustomPainter {
  const _SmoothSparklinePainter({
    required this.values,
    required this.color,
    required this.strokeWidth,
  });

  final List<int> values;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || values.length < 2) return;

    final minimum = values.reduce((a, b) => a < b ? a : b);
    final maximum = values.reduce((a, b) => a > b ? a : b);
    final range = (maximum - minimum).clamp(1, 1 << 62);
    final points = [
      for (var index = 0; index < values.length; index++)
        Offset(
          size.width * index / (values.length - 1),
          size.height -
              (values[index] - minimum) * size.height / range.toDouble(),
        ),
    ];
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var index = 0; index < points.length - 1; index++) {
      final previous = index == 0 ? points[index] : points[index - 1];
      final start = points[index];
      final end = points[index + 1];
      final next = index + 2 < points.length ? points[index + 2] : end;
      final control1 = start + (end - previous) / 6;
      final control2 = end - (next - start) / 6;
      path.cubicTo(
        control1.dx,
        control1.dy,
        control2.dx,
        control2.dy,
        end.dx,
        end.dy,
      );
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _SmoothSparklinePainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth;
}
