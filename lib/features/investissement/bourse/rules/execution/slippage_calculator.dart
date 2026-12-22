import '../../catalog/stock_definition.dart';

class SlippageCalculator {
  const SlippageCalculator();

  int apply({
    required StockDefinition stock,
    required int baseMinor,
    required int quantity,
  }) {
    if (stock.shares <= 0 || quantity <= stock.shares ~/ 100) return baseMinor;
    final excess = quantity - (stock.shares ~/ 100);
    final bps = excess * 10000 ~/ stock.shares;
    return baseMinor + (baseMinor * bps ~/ 10000);
  }
}
