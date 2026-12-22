import 'package:flutter/material.dart';

int stableSparklineSeed(String symbol, int variation) =>
    symbol.codeUnits.fold<int>(
      variation & 0x7fffffff,
      (hash, unit) => (hash * 31 + unit) & 0x7fffffff,
    );

class SmoothSparkline extends StatelessWidget {
  const SmoothSparkline({
    super.key,
    required this.seed,
    required this.color,
    this.positive = true,
    this.strokeWidth = 1.6,
  });

  final int seed;
  final Color color;
  final bool positive;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _SmoothSparklinePainter(
      seed: seed,
      color: color,
      positive: positive,
      strokeWidth: strokeWidth,
    ),
    child: const SizedBox.expand(),
  );
}

class _SmoothSparklinePainter extends CustomPainter {
  const _SmoothSparklinePainter({
    required this.seed,
    required this.color,
    required this.positive,
    required this.strokeWidth,
  });

  final int seed;
  final Color color;
  final bool positive;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    var state = seed & 0x7fffffff;
    double nextRandom() {
      state = (state * 1103515245 + 12345) & 0x7fffffff;
      return state / 0x7fffffff;
    }

    const pointCount = 22;
    final points = <Offset>[];
    var noise = 0.0;
    for (var index = 0; index < pointCount; index++) {
      noise = noise * 0.72 + (nextRandom() - 0.5) * 0.16;
      final progress = index / (pointCount - 1);
      final trend = positive ? progress * 0.38 : (1 - progress) * 0.38;
      final level = (0.30 + trend + noise).clamp(0.08, 0.92).toDouble();
      points.add(Offset(size.width * progress, size.height * (1 - level)));
    }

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
      oldDelegate.seed != seed ||
      oldDelegate.color != color ||
      oldDelegate.positive != positive ||
      oldDelegate.strokeWidth != strokeWidth;
}
