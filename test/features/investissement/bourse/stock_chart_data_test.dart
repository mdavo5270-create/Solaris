import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/investissement/bourse/contracts/stocks_api.dart';
import 'package:solaris/features/investissement/bourse/ui/widgets/stock_chart_data.dart';

void main() {
  final candles = [
    for (var index = 0; index < 800; index++)
      StockCandle(
        bucketStartTick: index,
        openMinor: index * 100 + 10,
        highMinor: index * 100 + 90,
        lowMinor: index * 100,
        closeMinor: index * 100 + 50,
        volume: index + 1,
      ),
  ];

  test('each range selects and compacts only its configured history', () {
    final expectations = <StockChartPeriod, (CandleResolution, int, int)>{
      StockChartPeriod.day: (CandleResolution.fiveMinutes, 288, 72),
      StockChartPeriod.week: (CandleResolution.hourly, 168, 84),
      StockChartPeriod.month: (CandleResolution.daily, 30, 30),
      StockChartPeriod.threeMonths: (CandleResolution.daily, 90, 90),
      StockChartPeriod.year: (CandleResolution.daily, 365, 92),
      StockChartPeriod.twoYears: (CandleResolution.daily, 730, 105),
    };

    for (final entry in expectations.entries) {
      final period = entry.key;
      final (resolution, sourceCount, visibleCount) = entry.value;
      final selected = selectStockChartCandles(period, candles);

      expect(period.resolution, resolution, reason: period.label);
      expect(selected, hasLength(visibleCount), reason: period.label);
      expect(
        selected.first.bucketStartTick,
        candles.length - sourceCount,
        reason: period.label,
      );
      expect(
        selected.first.openMinor,
        candles[candles.length - sourceCount].openMinor,
      );
      expect(selected.last.closeMinor, candles.last.closeMinor);
      expect(
        selected
            .map((candle) => candle.highMinor)
            .reduce((a, b) => a > b ? a : b),
        candles.last.highMinor,
        reason: period.label,
      );
      expect(
        selected
            .map((candle) => candle.lowMinor)
            .reduce((a, b) => a < b ? a : b),
        candles[candles.length - sourceCount].lowMinor,
        reason: period.label,
      );
    }
  });
}
