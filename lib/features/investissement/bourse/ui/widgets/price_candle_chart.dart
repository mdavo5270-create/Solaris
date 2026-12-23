import 'package:flutter/material.dart';

import '../../contracts/stocks_api.dart';

class PriceCandleChart extends StatelessWidget {
  const PriceCandleChart({
    super.key,
    this.height = 286,
    this.candles = const [],
  });

  final double height;
  final List<StockCandle> candles;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: CustomPaint(painter: _PriceChartPainter(candles: candles)),
  );
}

class _PriceChartPainter extends CustomPainter {
  const _PriceChartPainter({required this.candles});

  final List<StockCandle> candles;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final bounds = Offset.zero & size;
    canvas.drawRect(bounds, Paint()..color = const Color(0xFFFF980F));

    if (candles.isNotEmpty) _paintCandles(canvas, size);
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
      oldDelegate.candles != candles;
}
