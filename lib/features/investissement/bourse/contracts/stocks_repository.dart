import '../catalog/stock_definition.dart';
import 'stocks_api.dart';

class DividendCredit {
  const DividendCredit({required this.ticker, required this.amountMinor});

  final String ticker;
  final int amountMinor;
}

abstract class StocksRepository {
  Future<int> getCashMinor(String accountId);
  Future<bool> transfer(String fromAccountId, String toAccountId, int amountMinor);
  Future<bool> debitAccount(String accountId, int amountMinor);
  Future<void> creditAccount(String accountId, int amountMinor);
  Future<void> appendDividend(String ticker, int amountMinor);
  Future<int> getPriceMinor(String ticker);
  Future<Map<String, int>> getMarketPrices(List<StockDefinition> catalog);
  Future<void> setPriceMinor(String ticker, int priceMinor);
  Future<void> setMarketPrices(Map<String, int> prices);
  Future<void> creditAndAppendDividends(List<DividendCredit> credits);
  Future<StockPosition?> getPosition(String ticker);
  Future<void> savePosition(StockPosition position);
  Future<void> appendLedger({
    required String ticker,
    required int quantity,
    required int priceMinor,
    required int feesMinor,
    required OrderSide side,
  });
  Future<List<StockDefinition>> getCatalog();
  Future<List<StockQuote>> getQuotes();
  Future<List<StockPosition>> getPositions();
}
