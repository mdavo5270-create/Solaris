class ExDividendAdjuster {
  const ExDividendAdjuster();

  int adjust(int priceMinor, int annualYieldBps) =>
      (priceMinor - (priceMinor * annualYieldBps ~/ 40000))
          .clamp(1, 1 << 62)
          .toInt();
}
