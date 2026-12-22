class BrokerageFees {
  const BrokerageFees();

  int calculate(int grossMinor) {
    final percentage = grossMinor * 15 ~/ 10000;
    return percentage < 100 ? 100 : percentage;
  }
}
