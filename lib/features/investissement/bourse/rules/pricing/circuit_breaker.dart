class CircuitBreaker {
  const CircuitBreaker();

  int apply({
    required int currentMinor,
    required int proposedMinor,
    int limitBps = 500,
  }) {
    if (currentMinor <= 0) return proposedMinor > 0 ? proposedMinor : 1;
    final maximum = currentMinor + (currentMinor * limitBps ~/ 10000);
    final minimum = currentMinor - (currentMinor * limitBps ~/ 10000);
    if (proposedMinor > maximum) return maximum;
    if (proposedMinor < minimum) return minimum;
    return proposedMinor;
  }
}
