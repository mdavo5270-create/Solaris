class DeterministicRandom {
  const DeterministicRandom();

  int next({required int seed, required String ticker, required int tick}) {
    var value = seed ^ (ticker.hashCode & 0x7fffffff) ^ (tick * 747796405);
    value ^= value >> 16;
    value = (value * 0x45d9f3b) & 0x7fffffff;
    value ^= value >> 16;
    return value & 0x7fffffff;
  }

  double signedUnit({required int seed, required String ticker, required int tick}) {
    final value = next(seed: seed, ticker: ticker, tick: tick);
    return (value % 2000001 - 1000000) / 1000000;
  }
}
