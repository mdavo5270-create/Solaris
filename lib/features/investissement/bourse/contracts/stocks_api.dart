import '../catalog/stock_definition.dart';

enum OrderSide { buy, sell }

enum OrderResult { filled, insufficientFunds, insufficientShares, invalidQuantity }

class StockQuote {
  const StockQuote({
    required this.stock,
    required this.priceMinor,
    required this.change24hBps,
  });

  final StockDefinition stock;
  final int priceMinor;
  final int change24hBps;
}

class StockPosition {
  const StockPosition({
    required this.stock,
    required this.quantity,
    required this.averageCostMinor,
  });

  final StockDefinition stock;
  final int quantity;
  final int averageCostMinor;

  int marketValueMinor(int priceMinor) => quantity * priceMinor;
  int unrealizedGainMinor(int priceMinor) =>
      marketValueMinor(priceMinor) - quantity * averageCostMinor;
}

abstract class StocksApi {
  Future<int> getStocksCashMinor();
  Future<int> getCheckingCashMinor();
  Future<bool> depositToStocks(int amountMinor);
  Future<bool> withdrawFromStocks(int amountMinor);
  Future<List<StockQuote>> getQuotes();
  Future<List<StockPosition>> getPositions();
  Future<OrderResult> buy(StockDefinition stock, int quantity);
  Future<OrderResult> buyForAmount(StockDefinition stock, int amountMinor);
  Future<OrderResult> sell(StockDefinition stock, int quantity);
  Future<OrderResult> sellAll(StockDefinition stock);
}
