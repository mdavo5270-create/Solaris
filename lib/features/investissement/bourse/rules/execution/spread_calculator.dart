import '../../catalog/stock_definition.dart';

class SpreadCalculator {
  const SpreadCalculator();

  int buySpreadMinor(StockDefinition stock, int midMinor) =>
      (BigInt.from(midMinor) *
              BigInt.from(stock.floatShares > 1000000 ? 8 : 12) ~/
              BigInt.from(10000))
          .toInt();

  int sellSpreadMinor(StockDefinition stock, int midMinor) =>
      (BigInt.from(midMinor) *
              BigInt.from(stock.floatShares > 1000000 ? 8 : 12) ~/
              BigInt.from(10000))
          .toInt();
}
