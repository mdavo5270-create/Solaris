import '../market/int_math.dart';

/// Moyenne mobile simple ; null tant que la fenêtre n'est pas remplie.
List<int?> simpleMovingAverage(List<int> closes, int window) {
  var sum = 0;
  return [
    for (var i = 0; i < closes.length; i++)
      () {
        sum += closes[i];
        if (i >= window) sum -= closes[i - window];
        return i >= window - 1 ? sum ~/ window : null;
      }(),
  ];
}

class Fundamentals {
  const Fundamentals({
    required this.priceEarningsX10,
    required this.marketCapMinor,
    required this.dividendYieldBps,
    required this.betaPct,
    required this.availableShares,
    required this.floatShares,
    required this.high52Minor,
    required this.low52Minor,
    required this.fundamentalMinor,
  });

  /// PER × 10 (null si le bénéfice est nul).
  final int? priceEarningsX10;
  final BigInt marketCapMinor;
  final int dividendYieldBps;

  /// Bêta du catalogue, 100 = marché.
  final int betaPct;
  final int availableShares;
  final int floatShares;
  final int high52Minor;
  final int low52Minor;
  final int fundamentalMinor;

  static int? priceEarnings(int priceMinor, int epsMinor) =>
      epsMinor <= 0 ? null : mulDiv(priceMinor, 10, epsMinor);
}
