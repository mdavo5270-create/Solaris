import 'package:flutter/material.dart';

import '../../contracts/stocks_api.dart';

class PriceCandleChart extends StatelessWidget {
  const PriceCandleChart({
    super.key,
    required this.priceMinor,
    this.seed = '',
    this.positive = true,
    this.height = 286,
    this.candles = const [],
  });

  final int priceMinor;
  final String seed;
  final bool positive;
  final double height;
  final List<StockCandle> candles;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: CustomPaint(
      painter: _PriceChartPainter(
        priceMinor: priceMinor,
        seed: seed,
        positive: positive,
        candles: candles,
      ),
    ),
  );
}

class _PriceChartPainter extends CustomPainter {
  const _PriceChartPainter({
    required this.priceMinor,
    required this.seed,
    required this.positive,
    required this.candles,
  });

  final int priceMinor;
  final String seed;
  final bool positive;
  final List<StockCandle> candles;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final bounds = Offset.zero & size;
    canvas.drawRect(bounds, Paint()..color = const Color(0xFFFF980F));

    if (candles.isNotEmpty) {
      _paintCandles(canvas, size);
      return;
    }

    final seedValue = seed.codeUnits.fold<int>(priceMinor, (value, unit) {
      return (value * 31 + unit) & 0x7fffffff;
    });
    final points = <Offset>[];
    var level = 0.6;
    for (var index = 0; index < 36; index++) {
      final change = ((seedValue + index * 7919) % 19 - 9) / 55;
      level = (level + change + (positive ? 0.004 : -0.004)).clamp(0.08, 0.92);
      points.add(Offset(size.width * index / 35, size.height * (1 - level)));
    }

    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      line.lineTo(point.dx, point.dy);
    }
    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()..color = Colors.white.withValues(alpha: 0.13),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    final lowest = points.reduce(
      (left, right) => left.dy > right.dy ? left : right,
    );
    canvas.drawCircle(
      lowest,
      6,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final label = TextPainter(
      text: const TextSpan(
        text: 'MIN',
        style: TextStyle(
          color: Color(0xFF17191D),
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(
      canvas,
      Offset(
        (lowest.dx - label.width / 2).clamp(0, size.width - label.width),
        (lowest.dy + 12).clamp(0, size.height - label.height),
      ),
    );
  }

  void _paintCandles(Canvas canvas, Size size) {
    final top = candles
        .map((candle) => candle.highMinor)
        .reduce((a, b) => a > b ? a : b);
    final bottom = candles
        .map((candle) => candle.lowMinor)
        .reduce((a, b) => a < b ? a : b);
    final span = (top - bottom).clamp(1, 1 << 62);
    final spacing = size.width / candles.length;
    final bodyWidth = (spacing * 0.62).clamp(1.0, 7.0);
    final upPaint = Paint()
      ..color = const Color(0xFF173B2D)
      ..style = PaintingStyle.fill;
    final downPaint = Paint()
      ..color = const Color(0xFF682B2D)
      ..style = PaintingStyle.fill;
    final upWick = Paint()
      ..color = const Color(0xFF145D38)
      ..strokeWidth = 1.4;
    final downWick = Paint()
      ..color = const Color(0xFF771D24)
      ..strokeWidth = 1.4;
    double y(int price) => (top - price) * size.height / span.toDouble();

    for (var index = 0; index < candles.length; index++) {
      final candle = candles[index];
      final x = (index + 0.5) * spacing;
      final rising = candle.closeMinor >= candle.openMinor;
      final wick = rising ? upWick : downWick;
      final body = rising ? upPaint : downPaint;
      canvas.drawLine(
        Offset(x, y(candle.highMinor)),
        Offset(x, y(candle.lowMinor)),
        wick,
      );
      final bodyTop = y(
        candle.openMinor > candle.closeMinor
            ? candle.openMinor
            : candle.closeMinor,
      );
      final bodyBottom = y(
        candle.openMinor < candle.closeMinor
            ? candle.openMinor
            : candle.closeMinor,
      );
      canvas.drawRect(
        Rect.fromLTRB(
          x - bodyWidth / 2,
          bodyTop,
          x + bodyWidth / 2,
          bodyBottom > bodyTop ? bodyBottom : bodyTop + 1,
        ),
        body,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PriceChartPainter oldDelegate) =>
      oldDelegate.priceMinor != priceMinor ||
      oldDelegate.seed != seed ||
      oldDelegate.positive != positive ||
      oldDelegate.candles != candles;
}
