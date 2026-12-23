import '../../catalog/stock_definition.dart';

class SlippageCalculator {
  const SlippageCalculator();

  int apply({
    required StockDefinition stock,
    required int baseMinor,
    required int quantity,
  }) {
    if (stock.floatShares <= 0 || quantity <= stock.floatShares ~/ 100) {
      return baseMinor;
    }
    final excess = quantity - (stock.floatShares ~/ 100);
    final bps = excess * 10000 ~/ stock.floatShares;
    return baseMinor + (baseMinor * bps ~/ 10000);
  }
}
