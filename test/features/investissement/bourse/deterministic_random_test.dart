import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/investissement/bourse/catalog/stock_definition.dart';
import 'package:solaris/features/investissement/bourse/rules/pricing/deterministic_random.dart';
import 'package:solaris/features/investissement/bourse/rules/pricing/price_pipeline.dart';
import 'package:solaris/features/investissement/bourse/rules/pricing/stock_market_config.dart';

void main() {
  const random = DeterministicRandom();
  const stock = StockDefinition(
    ticker: 'TEST',
    name: 'Société test',
    sector: 'Technologie',
    initialPriceMinor: 12500,
    totalShares: 100000,
    floatShares: 80000,
    dividendYieldBps: 250,
    betaBps: 11000,
    volatility: MarketVolatility.medium,
    growth: false,
  );

  test('random streams are stable and isolated by ticker and tick', () {
    final value = random.next(seed: 8, ticker: stock.ticker, tick: 40);
    expect(random.next(seed: 8, ticker: stock.ticker, tick: 40), value);
    expect(random.next(seed: 8, ticker: 'OTHER', tick: 40), isNot(value));
    expect(random.next(seed: 8, ticker: stock.ticker, tick: 41), isNot(value));
  });

  test('price pipeline is deterministic for the same absolute tick', () {
    const pipeline = PricePipeline();
    final first = pipeline.nextPrice(
      stock: stock,
      currentPriceMinor: 12500,
      tick: 90,
      seed: 7,
      regime: MacroRegime.expansion,
    );
    final second = pipeline.nextPrice(
      stock: stock,
      currentPriceMinor: 12500,
      tick: 90,
      seed: 7,
      regime: MacroRegime.expansion,
    );
    expect(second, first);
    expect(first, greaterThan(0));
  });

  test('price limits stay exact when percentage products are very large', () {
    const pipeline = PricePipeline(
      config: StockMarketConfig(maxPriceMoveBps: 100),
    );
    const currentPrice = 9007199254740991;
    final maximumChange =
        BigInt.from(currentPrice) * BigInt.from(100) ~/ BigInt.from(10000);
    final nextPrice = pipeline.nextPrice(
      stock: stock,
      currentPriceMinor: currentPrice,
      tick: 90,
      seed: 7,
      regime: MacroRegime.expansion,
    );

    expect(
      nextPrice,
      inInclusiveRange(
        (BigInt.from(currentPrice) - maximumChange).toInt(),
        (BigInt.from(currentPrice) + maximumChange).toInt(),
      ),
    );
  });

  test(
    'each macro regime still produces a mix of rising and falling stocks',
    () {
      const pipeline = PricePipeline();
      final stocks = [
        for (var index = 0; index < 24; index++)
          StockDefinition(
            ticker: 'T$index',
            name: 'Société $index',
            sector: 'Technologie',
            initialPriceMinor: 100000,
            totalShares: 100000,
            floatShares: 80000,
            dividendYieldBps: 0,
            betaBps: 45 + index * 3,
            volatility: MarketVolatility.values[index % 4],
            growth: index.isEven,
          ),
      ];

      for (final regime in [MacroRegime.recession, MacroRegime.expansion]) {
        final prices = [
          for (var index = 0; index < stocks.length; index++)
            pipeline.nextPrice(
              stock: stocks[index],
              currentPriceMinor: 100000,
              tick: index + 10,
              seed: 42,
              regime: regime,
            ),
        ];
        expect(prices.any((price) => price > 100000), isTrue);
        expect(prices.any((price) => price < 100000), isTrue);
        expect(prices.toSet(), hasLength(greaterThan(1)));
      }
    },
  );
}
