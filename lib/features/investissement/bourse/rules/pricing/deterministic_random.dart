class DeterministicRandom {
  const DeterministicRandom();

  int next({required int seed, required String ticker, required int tick}) {
    const mask = 0x7fffffff;
    var value = BigInt.from(seed) & BigInt.from(mask);
    for (final rune in ticker.runes) {
      value =
          ((value ^ BigInt.from(rune)) * BigInt.from(16777619)) &
          BigInt.from(mask);
    }
    value ^= (BigInt.from(tick) * BigInt.from(747796405)) & BigInt.from(mask);
    value ^= value >> 16;
    value = (value * BigInt.from(0x45d9f3b)) & BigInt.from(mask);
    value ^= value >> 16;
    return (value & BigInt.from(mask)).toInt();
  }

  int signedBps({
    required int seed,
    required String ticker,
    required int tick,
  }) => next(seed: seed, ticker: ticker, tick: tick) % 20001 - 10000;
}
