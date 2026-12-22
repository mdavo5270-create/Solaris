import '../../catalog/stock_definition.dart';
import '../../contracts/price_stepper.dart';
import 'circuit_breaker.dart';
import 'deterministic_random.dart';
import 'mean_reversion.dart';

class PricePipeline implements PriceStepper {
  const PricePipeline();

  @override
  int nextPrice({
    required StockDefinition stock,
    required int currentPriceMinor,
    required int tick,
    required int seed,
    required MacroRegime regime,
  }) {
    final random = const DeterministicRandom()
        .signedUnit(seed: seed, ticker: stock.ticker, tick: tick);
    var fairValue = stock.initialPriceMinor;
    final macroBps = switch (regime) {
      MacroRegime.recession => -220,
      MacroRegime.stable => 35,
      MacroRegime.expansion => 180,
      MacroRegime.inflation => -80,
    };
    fairValue = fairValue +
        (fairValue * macroBps * stock.betaBps ~/ 1000000);
    var proposed = const MeanReversion().apply(
      currentMinor: currentPriceMinor,
      fairValueMinor: fairValue,
      betaBps: stock.betaBps,
    );
    final volatilityBps = switch (stock.volatility) {
      MarketVolatility.low => 35,
      MarketVolatility.medium => 75,
      MarketVolatility.high => 140,
      MarketVolatility.extreme => 260,
    };
    proposed +=
        (proposed * (random * volatilityBps).toInt() ~/ 1000000);
    proposed = const CircuitBreaker().apply(
      currentMinor: currentPriceMinor,
      proposedMinor: proposed,
    );
    return proposed < 1 ? 1 : proposed;
  }

  int computeNextPrice(
    StockDefinition stock,
    int currentPriceMinor,
    int tick,
    int seed,
    MacroRegime regime,
  ) =>
      nextPrice(
        stock: stock,
        currentPriceMinor: currentPriceMinor,
        tick: tick,
        seed: seed,
        regime: regime,
      );
}
