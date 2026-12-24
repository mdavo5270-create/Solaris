import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../contracts/stocks_api.dart';

class StockCandleSparkline extends StatelessWidget {
  const StockCandleSparkline({
    super.key,
    required this.candles,
    this.fallbackQuote,
  });

  final List<StockCandle> candles;
  final StockQuote? fallbackQuote;

  @override
  Widget build(BuildContext context) {
    final visibleCandles = candles.isEmpty && fallbackQuote != null
        ? [_fallbackCandle(fallbackQuote!)]
        : candles;
    return Semantics(
      label: 'Graphique miniature des cours de l’action',
      child: CustomPaint(
        painter: _StockCandleSparklinePainter(_compactCandles(visibleCandles)),
        child: const SizedBox.expand(),
      ),
    );
  }
}

StockCandle _fallbackCandle(StockQuote quote) {
  final denominator = 10000 + quote.change24hBps;
  final previous = denominator <= 0
      ? quote.priceMinor
      : (BigInt.from(quote.priceMinor) *
                BigInt.from(10000) ~/
                BigInt.from(denominator))
            .toInt();
  final high = math.max(previous, quote.priceMinor);
  final low = math.min(previous, quote.priceMinor);
  final spread = high == low
      ? math.max(1, quote.priceMinor ~/ 1000)
      : high - low;
  return StockCandle(
    bucketStartTick: 0,
    openMinor: previous,
    highMinor: high == low ? high + spread : high,
    lowMinor: high == low ? math.max(1, low - spread) : low,
    closeMinor: quote.priceMinor,
    volume: 0,
  );
}

List<StockCandle> _compactCandles(List<StockCandle> candles) {
  const maxCandles = 24;
  if (candles.length <= maxCandles) return candles;

  final groupSize = (candles.length / maxCandles).ceil();
  final compacted = <StockCandle>[];
  for (var start = 0; start < candles.length; start += groupSize) {
    final end = math.min(start + groupSize, candles.length);
    final group = candles.sublist(start, end);
    compacted.add(
      StockCandle(
        bucketStartTick: group.first.bucketStartTick,
        openMinor: group.first.openMinor,
        highMinor: group.map((candle) => candle.highMinor).reduce(math.max),
        lowMinor: group.map((candle) => candle.lowMinor).reduce(math.min),
        closeMinor: group.last.closeMinor,
        volume: group.fold(0, (total, candle) => total + candle.volume),
      ),
    );
  }
  return compacted;
}

class _StockCandleSparklinePainter extends CustomPainter {
  const _StockCandleSparklinePainter(this.candles);

  final List<StockCandle> candles;

  @override
  void paint(Canvas canvas, Size size) {
    if (candles.isEmpty || size.width <= 0 || size.height <= 0) return;

    final low = candles.map((candle) => candle.lowMinor).reduce(math.min);
    final high = candles.map((candle) => candle.highMinor).reduce(math.max);
    final range = math.max(1, high - low);
    const verticalPadding = 2.0;
    final plotHeight = math.max(1.0, size.height - verticalPadding * 2);
    double y(int price) =>
        size.height - verticalPadding - (price - low) * plotHeight / range;

    final slotWidth = size.width / candles.length;
    final bodyWidth = math.max(1.0, math.min(slotWidth * 0.62, 5.0));
    for (var index = 0; index < candles.length; index++) {
      final candle = candles[index];
      final x = slotWidth * (index + 0.5);
      final color = candle.closeMinor >= candle.openMinor
          ? AppColors.positive
          : AppColors.negative;
      final paint = Paint()
        ..color = color
        ..strokeWidth = 1;
      canvas.drawLine(
        Offset(x, y(candle.highMinor)),
        Offset(x, y(candle.lowMinor)),
        paint,
      );
      final openY = y(candle.openMinor);
      final closeY = y(candle.closeMinor);
      canvas.drawRect(
        Rect.fromLTWH(
          x - bodyWidth / 2,
          math.min(openY, closeY),
          bodyWidth,
          math.max(1, (openY - closeY).abs()),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_StockCandleSparklinePainter oldDelegate) =>
      oldDelegate.candles != candles;
}
