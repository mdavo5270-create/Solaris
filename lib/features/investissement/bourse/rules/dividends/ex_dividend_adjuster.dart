class ExDividendAdjuster {
  const ExDividendAdjuster();

  int dividendPerShareMinor(int priceMinor, int annualYieldBps) =>
      (BigInt.from(priceMinor) *
              BigInt.from(annualYieldBps) ~/
              BigInt.from(40000))
          .toInt();

  int adjustByDividend(int priceMinor, int dividendPerShareMinor) {
    final adjusted =
        BigInt.from(priceMinor) - BigInt.from(dividendPerShareMinor);
    final minimum = BigInt.one;
    final maximum = BigInt.one << 62;
    if (adjusted < minimum) return minimum.toInt();
    if (adjusted > maximum) return maximum.toInt();
    return adjusted.toInt();
  }

  int adjust(int priceMinor, int annualYieldBps) => adjustByDividend(
    priceMinor,
    dividendPerShareMinor(priceMinor, annualYieldBps),
  );
}
