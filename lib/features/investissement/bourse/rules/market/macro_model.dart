import 'market_random.dart';

enum MarketRegime {
  expansion(
    'Expansion',
    driftPpm: 12,
    volatilityPct: 100,
    rateBps: 300,
    inflationBps: 220,
    sentimentBps: 3500,
  ),
  overheat(
    'Surchauffe',
    driftPpm: 6,
    volatilityPct: 120,
    rateBps: 475,
    inflationBps: 480,
    sentimentBps: 4500,
  ),
  slowdown(
    'Ralentissement',
    driftPpm: -5,
    volatilityPct: 110,
    rateBps: 450,
    inflationBps: 300,
    sentimentBps: -1500,
  ),
  crisis(
    'Crise',
    driftPpm: -15,
    volatilityPct: 170,
    rateBps: 200,
    inflationBps: 120,
    sentimentBps: -6000,
  ),
  recovery(
    'Reprise',
    driftPpm: 10,
    volatilityPct: 115,
    rateBps: 175,
    inflationBps: 160,
    sentimentBps: 1500,
  );

  const MarketRegime(
    this.label, {
    required this.driftPpm,
    required this.volatilityPct,
    required this.rateBps,
    required this.inflationBps,
    required this.sentimentBps,
  });

  final String label;

  /// Dérive de la valeur fondamentale, en parties par million et par tick.
  final int driftPpm;
  final int volatilityPct;
  final int rateBps;
  final int inflationBps;
  final int sentimentBps;
}

class MacroSnapshot {
  const MacroSnapshot({
    required this.regime,
    required this.policyRateBps,
    required this.inflationBps,
    required this.sentimentBps,
    required this.tick,
  });

  final MarketRegime regime;
  final int policyRateBps;
  final int inflationBps;
  final int sentimentBps;
  final int tick;
}

/// Cycle expansion → surchauffe → ralentissement → crise → reprise.
/// Fonction pure de la graine et du tick.
abstract final class MacroModel {
  static final _key = MarketRandom.key('macro');

  static MarketRegime regimeAt(int seed, int tick, int regimeTicks) {
    final phase = MarketRandom.next(seed, _key, 0) % MarketRegime.values.length;
    final block = tick <= 0 ? 0 : tick ~/ regimeTicks;
    return MarketRegime.values[(phase + block) % MarketRegime.values.length];
  }

  static MacroSnapshot snapshot(
    int seed,
    int tick,
    int regimeTicks,
    int ticksPerDay,
  ) {
    final regime = regimeAt(seed, tick, regimeTicks);
    final day = tick ~/ ticksPerDay;
    int noise(int salt, int range) =>
        MarketRandom.signed(seed, _key, day, salt) * range ~/ 10000;
    return MacroSnapshot(
      regime: regime,
      policyRateBps: regime.rateBps + noise(1, 25),
      inflationBps: regime.inflationBps + noise(2, 40),
      sentimentBps: regime.sentimentBps + noise(3, 1200),
      tick: tick,
    );
  }
}
