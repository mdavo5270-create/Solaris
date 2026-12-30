import '../catalog/stock_definition.dart';

enum OrderSide { buy, sell }

enum OrderResult {
  filled,
  insufficientFunds,
  insufficientShares,
  insufficientAvailableShares,
  invalidQuantity,
  marketUpdating,

  /// Ordre avancé accepté et en attente.
  placed,
  invalidPrice,
}

enum CandleResolution { fiveMinutes, hourly, daily }

class StockCandle {
  const StockCandle({
    required this.bucketStartTick,
    required this.openMinor,
    required this.highMinor,
    required this.lowMinor,
    required this.closeMinor,
    required this.volume,
  });

  final int bucketStartTick;
  final int openMinor;
  final int highMinor;
  final int lowMinor;
  final int closeMinor;
  final int volume;
}

class StockQuote {
  const StockQuote({
    required this.stock,
    required this.priceMinor,
    required this.change24hBps,
    int? availableShares,
    this.holdingTarget = false,
    this.sealedByHolding = false,
  }) : _availableShares = availableShares;

  final StockDefinition stock;
  final int priceMinor;
  final int change24hBps;
  final bool holdingTarget;
  final bool sealedByHolding;
  final int? _availableShares;
  int get availableShares => _availableShares ?? stock.floatShares;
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
  Future<List<StockCandle>> getCandles(
    String ticker,
    CandleResolution resolution,
  );
  Future<bool> isFavorite(String ticker);
  Future<void> setFavorite(String ticker, bool isFavorite);
  Future<int> advanceMarket();
  Future<OrderResult> buy(StockDefinition stock, int quantity);
  Future<OrderResult> buyForAmount(StockDefinition stock, int amountMinor);
  Future<OrderResult> sell(StockDefinition stock, int quantity);
  Future<OrderResult> sellAll(StockDefinition stock);
}
