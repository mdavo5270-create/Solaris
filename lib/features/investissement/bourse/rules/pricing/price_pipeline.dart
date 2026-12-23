import '../../catalog/stock_definition.dart';
import '../../contracts/price_stepper.dart';
import 'circuit_breaker.dart';
import 'deterministic_random.dart';
import 'mean_reversion.dart';
import 'stock_market_config.dart';

class PricePipeline implements PriceStepper {
  const PricePipeline({this.config = const StockMarketConfig()});

  final StockMarketConfig config;

  @override
  int nextPrice({
    required StockDefinition stock,
    required int currentPriceMinor,
    required int tick,
    required int seed,
    required MacroRegime regime,
  }) {
    const random = DeterministicRandom();
    final noiseBps = random.signedBps(
      seed: seed,
      ticker: stock.ticker,
      tick: tick,
    );
    final volatilityClassBps = switch (stock.volatility) {
      MarketVolatility.low => 0,
      MarketVolatility.medium => 6,
      MarketVolatility.high => 14,
      MarketVolatility.extreme => 28,
    };
    final volatilityBps =
        config.baseVolatilityBps +
        stock.betaBps * config.betaVolatilityScale ~/ 100 +
        volatilityClassBps;
    final randomMoveBps = noiseBps * volatilityBps ~/ 10000;
    final macroBps = switch (regime) {
      MacroRegime.recession => -12,
      MacroRegime.stable => 0,
      MacroRegime.expansion => 12,
      MacroRegime.inflation => -6,
    };
    final betaAdjustedMacroBps = macroBps * stock.betaBps ~/ 100;
    var proposed =
        currentPriceMinor +
        currentPriceMinor * (randomMoveBps + betaAdjustedMacroBps) ~/ 10000;
    final reverted = const MeanReversion().apply(
      currentMinor: currentPriceMinor,
      fairValueMinor: stock.initialPriceMinor,
      strengthBps: config.meanReversionBps,
    );
    proposed += reverted - currentPriceMinor;
    if (config.rareJumpChancePerMillion > 0 &&
        random.next(seed: seed, ticker: '${stock.ticker}:jump', tick: tick) %
                1000000 <
            config.rareJumpChancePerMillion) {
      final jumpRange = config.rareJumpMaxBps - config.rareJumpMinBps + 1;
      final jumpBps =
          config.rareJumpMinBps +
          random.next(
                seed: seed,
                ticker: '${stock.ticker}:jump-size',
                tick: tick,
              ) %
              jumpRange;
      final direction =
          random.next(
                    seed: seed,
                    ticker: '${stock.ticker}:jump-direction',
                    tick: tick,
                  ) %
                  2 ==
              0
          ? -1
          : 1;
      proposed += proposed * jumpBps * direction ~/ 10000;
    }
    proposed = const CircuitBreaker().apply(
      currentMinor: currentPriceMinor,
      proposedMinor: proposed,
      limitBps: config.maxPriceMoveBps,
    );
    return proposed < 1 ? 1 : proposed;
  }

  int computeNextPrice(
    StockDefinition stock,
    int currentPriceMinor,
    int tick,
    int seed,
    MacroRegime regime,
  ) => nextPrice(
    stock: stock,
    currentPriceMinor: currentPriceMinor,
    tick: tick,
    seed: seed,
    regime: regime,
  );
}
