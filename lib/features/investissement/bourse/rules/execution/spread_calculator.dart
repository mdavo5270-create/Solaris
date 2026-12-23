import '../../catalog/stock_definition.dart';

class SpreadCalculator {
  const SpreadCalculator();

  int buySpreadMinor(StockDefinition stock, int midMinor) =>
      midMinor * (stock.floatShares > 1000000 ? 8 : 12) ~/ 10000;

  int sellSpreadMinor(StockDefinition stock, int midMinor) =>
      midMinor * (stock.floatShares > 1000000 ? 8 : 12) ~/ 10000;
}
