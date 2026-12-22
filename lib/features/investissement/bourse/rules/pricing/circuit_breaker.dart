class CircuitBreaker {
  const CircuitBreaker();

  int apply({required int currentMinor, required int proposedMinor}) {
    if (currentMinor <= 0) return proposedMinor > 0 ? proposedMinor : 1;
    final maximum = currentMinor + (currentMinor * 5 ~/ 100);
    final minimum = currentMinor - (currentMinor * 5 ~/ 100);
    if (proposedMinor > maximum) return maximum;
    if (proposedMinor < minimum) return minimum;
    return proposedMinor;
  }
}
