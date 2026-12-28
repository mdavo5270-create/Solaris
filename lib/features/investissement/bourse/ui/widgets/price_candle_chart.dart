import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/format/money_format.dart';
import '../../../../../core/theme/app_theme.dart';
import '../../contracts/stocks_api.dart';

class PriceCandleChart extends StatefulWidget {
  const PriceCandleChart({
    super.key,
    this.height = 286,
    this.candles = const [],
    this.overlays = const [],
    this.showVolume = false,
  });

  /// Moyennes mobiles alignées sur [candles].
  final List<({List<int?> values, Color color})> overlays;
  final bool showVolume;

  final double height;
  final List<StockCandle> candles;

  @override
  State<PriceCandleChart> createState() => _PriceCandleChartState();
}

class _PriceCandleChartState extends State<PriceCandleChart> {
  int? _selectedIndex;

  @override
  void didUpdateWidget(covariant PriceCandleChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.candles != widget.candles) _selectedIndex = null;
  }

  void _selectCandle(Offset position, double width) {
    final plotWidth = width - _PriceChartPainter.axisWidth;
    if (widget.candles.isEmpty ||
        position.dx < 0 ||
        position.dx >= plotWidth ||
        plotWidth <= 0) {
      return;
    }
    final index = (position.dx / plotWidth * widget.candles.length)
        .floor()
        .clamp(0, widget.candles.length - 1)
        .toInt();
    if (index != _selectedIndex) setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedIndex;
    return Semantics(
      label: 'Graphique historique des cours',
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: widget.candles.isEmpty
            ? const Center(
                child: Text(
                  'Aucun historique disponible pour cette période.',
                  style: TextStyle(color: AppColors.muted, fontSize: 13),
                ),
              )
            : LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final safeIndex = selected
                      ?.clamp(0, widget.candles.length - 1)
                      .toInt();
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (details) =>
                        _selectCandle(details.localPosition, width),
                    onHorizontalDragStart: (details) =>
                        _selectCandle(details.localPosition, width),
                    onHorizontalDragUpdate: (details) =>
                        _selectCandle(details.localPosition, width),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CustomPaint(
                          painter: _PriceChartPainter(
                            candles: widget.candles,
                            selectedIndex: safeIndex,
                            overlays: widget.overlays,
                            showVolume: widget.showVolume,
                          ),
                        ),
                        if (safeIndex != null)
                          Positioned(
                            top: 8,
                            left: 8,
                            right: _PriceChartPainter.axisWidth + 8,
                            child: _CandleTooltip(
                              candle: widget.candles[safeIndex],
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _CandleTooltip extends StatelessWidget {
  const _CandleTooltip({required this.candle});

  final StockCandle candle;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.surface.withValues(alpha: 0.96),
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: AppColors.outline),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      child: Wrap(
        spacing: 10,
        runSpacing: 4,
        children: [
          _TooltipValue('Ouverture', candle.openMinor),
          _TooltipValue('Plus haut', candle.highMinor),
          _TooltipValue('Plus bas', candle.lowMinor),
          _TooltipValue('Clôture', candle.closeMinor),
        ],
      ),
    ),
  );
}

class _TooltipValue extends StatelessWidget {
  const _TooltipValue(this.label, this.valueMinor);

  final String label;
  final int valueMinor;

  @override
  Widget build(BuildContext context) => Text(
    '$label ${formatLira(valueMinor)}',
    style: const TextStyle(
      color: Colors.white,
      fontSize: 10,
      fontWeight: FontWeight.w600,
    ),
  );
}

class _PriceChartPainter extends CustomPainter {
  const _PriceChartPainter({
    required this.candles,
    required this.selectedIndex,
    this.overlays = const [],
    this.showVolume = false,
  });

  final List<({List<int?> values, Color color})> overlays;
  final bool showVolume;

  static const axisWidth = 82.0;
  static const _chartBackground = Color(0xFF0A0B0E);
  static const _upColor = Color(0xFF10B981);
  static const _downColor = Color(0xFFEF4444);

  final List<StockCandle> candles;
  final int? selectedIndex;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    canvas.drawRect(Offset.zero & size, Paint()..color = _chartBackground);
    if (candles.isEmpty) return;

    final highMinor = candles
        .map((candle) => candle.highMinor)
        .reduce((a, b) => a > b ? a : b);
    final lowMinor = candles
        .map((candle) => candle.lowMinor)
        .reduce((a, b) => a < b ? a : b);
    final plotRight = math.max(0.0, size.width - axisWidth).toDouble();
    const topPadding = 14.0;
    const bottomPadding = 14.0;
    final plotHeight = math
        .max(1.0, size.height - topPadding - bottomPadding)
        .toDouble();
    final priceSpan = highMinor - lowMinor;
    double y(int priceMinor) {
      if (priceSpan <= 0) return topPadding + plotHeight / 2;
      return topPadding +
          (highMinor - priceMinor) * plotHeight / priceSpan.toDouble();
    }

    _paintGridAndAxis(
      canvas,
      size,
      plotRight: plotRight,
      topPadding: topPadding,
      plotHeight: plotHeight,
      highMinor: highMinor,
      priceSpan: priceSpan,
    );
    _paintCandles(
      canvas,
      plotRight: plotRight,
      topPadding: topPadding,
      plotBottom: size.height - bottomPadding,
      y: y,
    );
    if (plotRight <= 0) return;
    final spacing = plotRight / candles.length;
    if (showVolume) {
      final most = candles.fold(1, (m, c) => c.volume > m ? c.volume : m);
      for (var i = 0; i < candles.length; i++) {
        final barHeight = plotHeight * 0.18 * candles[i].volume / most;
        canvas.drawRect(
          Rect.fromLTWH(
            i * spacing + spacing * 0.15,
            size.height - bottomPadding - barHeight,
            spacing * 0.7,
            barHeight,
          ),
          Paint()..color = AppColors.muted.withValues(alpha: 0.35),
        );
      }
    }
    for (final overlay in overlays) {
      final path = Path();
      var started = false;
      for (var i = 0; i < overlay.values.length; i++) {
        final value = overlay.values[i];
        if (value == null) continue;
        final x = (i + 0.5) * spacing;
        started ? path.lineTo(x, y(value)) : path.moveTo(x, y(value));
        started = true;
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = overlay.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }
  }

  void _paintGridAndAxis(
    Canvas canvas,
    Size size, {
    required double plotRight,
    required double topPadding,
    required double plotHeight,
    required int highMinor,
    required int priceSpan,
  }) {
    final grid = Paint()
      ..color = AppColors.outline.withValues(alpha: 0.55)
      ..strokeWidth = 1;
    for (var index = 0; index < 4; index++) {
      final fraction = index / 3;
      final y = topPadding + plotHeight * fraction;
      canvas.drawLine(Offset(0, y), Offset(plotRight, y), grid);
      final offsetMinor =
          BigInt.from(priceSpan) * BigInt.from(index) ~/ BigInt.from(3);
      final labelMinor = highMinor - offsetMinor.toInt();
      final label = TextPainter(
        text: TextSpan(
          text: formatLira(labelMinor),
          style: const TextStyle(color: AppColors.muted, fontSize: 9),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: axisWidth - 5);
      label.paint(
        canvas,
        Offset(
          plotRight + 5,
          (y - label.height / 2)
              .clamp(0, size.height - label.height)
              .toDouble(),
        ),
      );
    }
  }

  void _paintCandles(
    Canvas canvas, {
    required double plotRight,
    required double topPadding,
    required double plotBottom,
    required double Function(int) y,
  }) {
    if (plotRight <= 0) return;
    final spacing = plotRight / candles.length;
    final bodyWidth = math.max(1.0, math.min(spacing * 0.72, 18.0)).toDouble();
    for (var index = 0; index < candles.length; index++) {
      final candle = candles[index];
      final x = (index + 0.5) * spacing;
      final color = candle.closeMinor >= candle.openMinor
          ? _upColor
          : _downColor;
      final wick = Paint()
        ..color = color
        ..strokeWidth = 1.2;
      canvas.drawLine(
        Offset(x, y(candle.highMinor)),
        Offset(x, y(candle.lowMinor)),
        wick,
      );
      final openY = y(candle.openMinor);
      final closeY = y(candle.closeMinor);
      final bodyTop = math.min(openY, closeY);
      final bodyBottom = math.max(openY, closeY);
      canvas.drawRect(
        Rect.fromLTRB(
          x - bodyWidth / 2,
          bodyTop,
          x + bodyWidth / 2,
          math.max(bodyTop + 1, bodyBottom).toDouble(),
        ),
        Paint()..color = color,
      );
    }

    final index = selectedIndex;
    if (index != null && index >= 0 && index < candles.length) {
      final x = (index + 0.5) * spacing;
      canvas.drawLine(
        Offset(x, topPadding),
        Offset(x, plotBottom),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.45)
          ..strokeWidth = 1,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PriceChartPainter oldDelegate) =>
      oldDelegate.candles != candles ||
      oldDelegate.overlays != overlays ||
      oldDelegate.showVolume != showVolume ||
      oldDelegate.selectedIndex != selectedIndex;
}
