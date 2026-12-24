import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../contracts/stocks_api.dart';

class StockCandleSparkline extends StatelessWidget {
  const StockCandleSparkline({super.key, required this.candles});

  final List<StockCandle> candles;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Graphique miniature des cours de l’action',
      child: CustomPaint(
        painter: _StockCandleSparklinePainter(_compactCandles(candles)),
        child: const SizedBox.expand(),
      ),
    );
  }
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

  static const _neutralColor = Color(0xFF687080);

  final List<StockCandle> candles;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    if (candles.length <= 1) {
      final y = size.height / 2;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = _neutralColor.withValues(alpha: 0.65)
          ..strokeWidth = 1.2,
      );
      return;
    }

    final firstClose = candles.first.closeMinor;
    final lastClose = candles.last.closeMinor;
    final color = lastClose >= firstClose
        ? AppColors.positive
        : AppColors.negative;
    final closes = candles.map((candle) => candle.closeMinor).toList();
    final low = closes.reduce((a, b) => a < b ? a : b);
    final high = closes.reduce((a, b) => a > b ? a : b);
    final actualRange = high - low;
    final range = math.max(1, actualRange).toDouble();
    const verticalPadding = 2.0;
    final plotHeight = math
        .max(1.0, size.height - verticalPadding * 2)
        .toDouble();
    final points = <Offset>[
      for (var index = 0; index < closes.length; index++)
        Offset(
          size.width * index / (closes.length - 1),
          actualRange == 0
              ? size.height / 2
              : size.height -
                    verticalPadding -
                    (closes[index] - low) * plotHeight / range,
        ),
    ];
    final line = _smoothPath(points);
    final fill = Path.from(line)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.24), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.min(2.0, math.max(1.2, size.width / 80)).toDouble()
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  Path _smoothPath(List<Offset> points) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var index = 0; index < points.length - 1; index++) {
      final current = points[index];
      final next = points[index + 1];
      final midpoint = Offset(
        (current.dx + next.dx) / 2,
        (current.dy + next.dy) / 2,
      );
      path.quadraticBezierTo(current.dx, current.dy, midpoint.dx, midpoint.dy);
    }
    path.lineTo(points.last.dx, points.last.dy);
    return path;
  }

  @override
  bool shouldRepaint(_StockCandleSparklinePainter oldDelegate) =>
      oldDelegate.candles != candles;
}
