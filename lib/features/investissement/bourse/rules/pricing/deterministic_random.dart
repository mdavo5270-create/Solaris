class DeterministicRandom {
  const DeterministicRandom();

  int next({required int seed, required String ticker, required int tick}) {
    var value = seed & 0x7fffffff;
    for (final rune in ticker.runes) {
      value = ((value ^ rune) * 16777619) & 0x7fffffff;
    }
    value ^= (tick * 747796405) & 0x7fffffff;
    value ^= value >> 16;
    value = (value * 0x45d9f3b) & 0x7fffffff;
    value ^= value >> 16;
    return value & 0x7fffffff;
  }

  int signedBps({
    required int seed,
    required String ticker,
    required int tick,
  }) => next(seed: seed, ticker: ticker, tick: tick) % 20001 - 10000;
}
