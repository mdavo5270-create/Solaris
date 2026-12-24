import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme.dart';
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
  Widget build(BuildContext context) => Semantics(
    label: 'Graphique historique des cours',
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: candles.isEmpty
          ? const Center(
              child: Text(
                'Aucun historique disponible pour cette période.',
                style: TextStyle(color: AppColors.muted, fontSize: 13),
              ),
            )
          : CustomPaint(painter: _PriceChartPainter(candles: candles)),
    ),
  );
}

class _PriceChartPainter extends CustomPainter {
  const _PriceChartPainter({required this.candles});

  static const _chartBackground = Color(0xFF0A0B0E);
  static const _upColor = Color(0xFF10B981);
  static const _downColor = Color(0xFFEF4444);

  final List<StockCandle> candles;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final bounds = Offset.zero & size;
    canvas.drawRect(bounds, Paint()..color = _chartBackground);
    _paintGrid(canvas, size);
    _paintCandles(canvas, size);
  }

  void _paintGrid(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.outline.withValues(alpha: 0.55)
      ..strokeWidth = 1;
    for (var index = 1; index < 5; index++) {
      final y = size.height * index / 5;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  void _paintCandles(Canvas canvas, Size size) {
    final high = candles
        .map((candle) => candle.highMinor)
        .reduce((a, b) => a > b ? a : b);
    final low = candles
        .map((candle) => candle.lowMinor)
        .reduce((a, b) => a < b ? a : b);
    final span = (high - low).clamp(1, 1 << 62);
    final spacing = size.width / candles.length;
    final bodyWidth = (spacing * 0.62).clamp(1.0, 7.0);
    const verticalPadding = 8.0;
    final plotHeight = size.height - verticalPadding * 2;
    double y(int price) =>
        size.height -
        verticalPadding -
        (price - low) * plotHeight / span.toDouble();
    final closes = Path();

    for (var index = 0; index < candles.length; index++) {
      final candle = candles[index];
      final x = (index + 0.5) * spacing;
      final rising = candle.closeMinor >= candle.openMinor;
      final color = rising ? _upColor : _downColor;
      final wick = Paint()
        ..color = color
        ..strokeWidth = 1.2;
      final body = Paint()..color = color;
      canvas.drawLine(
        Offset(x, y(candle.highMinor)),
        Offset(x, y(candle.lowMinor)),
        wick,
      );
      final openY = y(candle.openMinor);
      final closeY = y(candle.closeMinor);
      final bodyTop = openY < closeY ? openY : closeY;
      final bodyBottom = openY > closeY ? openY : closeY;
      canvas.drawRect(
        Rect.fromLTRB(
          x - bodyWidth / 2,
          bodyTop,
          x + bodyWidth / 2,
          bodyBottom > bodyTop ? bodyBottom : bodyTop + 1,
        ),
        body,
      );
      index == 0 ? closes.moveTo(x, closeY) : closes.lineTo(x, closeY);
    }

    canvas.drawPath(
      closes,
      Paint()
        ..color = AppColors.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _PriceChartPainter oldDelegate) =>
      oldDelegate.candles != candles;
}
