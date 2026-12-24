class CircuitBreaker {
  const CircuitBreaker();

  int apply({
    required int currentMinor,
    required int proposedMinor,
    int limitBps = 500,
  }) {
    if (currentMinor <= 0) return proposedMinor > 0 ? proposedMinor : 1;
    final change =
        BigInt.from(currentMinor) * BigInt.from(limitBps) ~/ BigInt.from(10000);
    final maximum = BigInt.from(currentMinor) + change;
    final minimum = BigInt.from(currentMinor) - change;
    final proposed = BigInt.from(proposedMinor);
    if (proposed > maximum) return maximum.toInt();
    if (proposed < minimum) return minimum.toInt();
    return proposedMinor;
  }
}
