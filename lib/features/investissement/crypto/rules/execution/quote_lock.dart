/// Prix garanti pendant 30 secondes, utilisable une seule fois.
class QuoteLock {
  const QuoteLock({
    required this.symbol,
    required this.priceMinor,
    required this.feeBps,
    required this.availableUnits,
    required this.createdAt,
  });

  static const duration = Duration(seconds: 30);

  final String symbol;
  final int priceMinor;
  final int feeBps;
  final int availableUnits;
  final DateTime createdAt;

  DateTime get expiresAt => createdAt.add(duration);

  bool isExpired(DateTime now) =>
      !now.isBefore(expiresAt) || now.isBefore(createdAt);

  int remainingSeconds(DateTime now) {
    if (isExpired(now)) return 0;
    return (expiresAt.difference(now).inMilliseconds + 999) ~/ 1000;
  }
}
