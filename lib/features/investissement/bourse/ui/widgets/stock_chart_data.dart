import 'dart:math' as math;

import '../../contracts/stocks_api.dart';

enum StockChartPeriod {
  day('1J', CandleResolution.fiveMinutes, 288, 90),
  week('1S', CandleResolution.hourly, 168, 90),
  month('1M', CandleResolution.daily, 30, 30),
  threeMonths('3M', CandleResolution.daily, 90, 90),
  year('1A', CandleResolution.daily, 365, 120),
  twoYears('2A', CandleResolution.daily, 730, 120);

  const StockChartPeriod(
    this.label,
    this.resolution,
    this.candleLimit,
    this.visibleLimit,
  );

  final String label;
  final CandleResolution resolution;
  final int candleLimit;
  final int visibleLimit;

  static StockChartPeriod fromLabel(String label) => values.firstWhere(
    (period) => period.label == label,
    orElse: () => throw ArgumentError.value(label, 'label'),
  );
}

List<StockCandle> selectStockChartCandles(
  StockChartPeriod period,
  List<StockCandle> candles,
) {
  final start = math.max(0, candles.length - period.candleLimit);
  final selected = candles.sublist(start);
  if (selected.length <= period.visibleLimit) return selected;

  final groupSize = (selected.length / period.visibleLimit).ceil();
  final compacted = <StockCandle>[];
  for (var start = 0; start < selected.length; start += groupSize) {
    final end = math.min(start + groupSize, selected.length);
    final group = selected.sublist(start, end);
    var highMinor = group.first.highMinor;
    var lowMinor = group.first.lowMinor;
    var volume = 0;
    for (final candle in group) {
      highMinor = math.max(highMinor, candle.highMinor);
      lowMinor = math.min(lowMinor, candle.lowMinor);
      volume += candle.volume;
    }
    compacted.add(
      StockCandle(
        bucketStartTick: group.first.bucketStartTick,
        openMinor: group.first.openMinor,
        highMinor: highMinor,
        lowMinor: lowMinor,
        closeMinor: group.last.closeMinor,
        volume: volume,
      ),
    );
  }
  return compacted;
}
