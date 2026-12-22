import 'dart:math';

import '../catalog/stock_definition.dart';
import '../contracts/market_calendar.dart';
import '../contracts/stocks_repository.dart';
import '../rules/dividends/dividend_schedule.dart';
import '../rules/dividends/ex_dividend_adjuster.dart';
import '../rules/pricing/price_pipeline.dart';

class OfflineCatchupService {
  OfflineCatchupService({
    required this.repository,
    required this.calendar,
  });

  final StocksRepository repository;
  final MarketCalendar calendar;

  int calculateTicks(DateTime now, DateTime lastTickTime) {
    final elapsed = now.difference(lastTickTime);
    final ticks = elapsed.inSeconds ~/ 50;
    return min(ticks, 360);
  }

  Future<int> catchUp(List<StockDefinition> catalog) async {
    final now = DateTime.now();
    final last = await calendar.restoreLastTickTime();
    final ticks = calculateTicks(now, last);
    final pipeline = const PricePipeline();
    final prices = await repository.getMarketPrices(catalog);
    final positions = await repository.getPositions();
    final quantitiesByTicker = {
      for (final position in positions)
        position.stock.ticker: position.quantity,
    };
    final dividends = <DividendCredit>[];
    for (var tick = 1; tick <= ticks; tick++) {
      for (final stock in catalog) {
        var price = prices[stock.ticker] ?? stock.initialPriceMinor;
        price = pipeline.nextPrice(
          stock: stock,
          currentPriceMinor: price,
          tick: tick,
          seed: last.millisecondsSinceEpoch,
          regime: MacroRegime.stable,
        );
        if (const DividendSchedule().isPaymentTick(tick)) {
          price = const ExDividendAdjuster().adjust(
            price,
            stock.dividendYieldBps,
          );
          final quantity = quantitiesByTicker[stock.ticker] ?? 0;
          if (quantity > 0) {
            final dividendPerShare =
                price * stock.dividendYieldBps ~/ 40000;
            final amount = quantity * dividendPerShare;
            if (amount > 0) {
              dividends.add(
                DividendCredit(
                  ticker: stock.ticker,
                  amountMinor: amount,
                ),
              );
            }
          }
        }
        prices[stock.ticker] = price;
      }
    }
    await repository.setMarketPrices(prices);
    await repository.creditAndAppendDividends(dividends);
    await calendar.saveLastTickTime(now);
    return ticks;
  }
}
