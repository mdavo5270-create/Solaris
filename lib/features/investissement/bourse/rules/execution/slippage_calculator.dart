import '../../catalog/stock_definition.dart';

class SlippageCalculator {
  const SlippageCalculator();

  int apply({
    required StockDefinition stock,
    required int baseMinor,
    required int quantity,
    bool isBuy = true,
  }) {
    if (stock.floatShares <= 0 || quantity <= stock.floatShares ~/ 100) {
      return baseMinor;
    }
    final excess =
        BigInt.from(quantity) - BigInt.from(stock.floatShares ~/ 100);
    final bps = excess * BigInt.from(10000) ~/ BigInt.from(stock.floatShares);
    final impact = BigInt.from(baseMinor) * bps ~/ BigInt.from(10000);
    final adjusted = BigInt.from(baseMinor) + (isBuy ? impact : -impact);
    if (!isBuy && adjusted < BigInt.one) return 1;
    return adjusted.toInt();
  }
}
