import '../catalog/stock_definition.dart';
import 'stocks_api.dart';
import '../rules/execution/fill_calculator.dart';
import '../rules/pricing/stock_market_config.dart';

class DividendCredit {
  const DividendCredit({required this.ticker, required this.amountMinor});

  final String ticker;
  final int amountMinor;
}

abstract class StocksRepository {
  Future<void> initializeMarket(StockMarketConfig config);
  Future<int> catchUp(StockMarketConfig config, DateTime now);
  Future<int> advanceMarket(DateTime now);
  Future<int> getCashMinor(String accountId);
  Future<bool> transfer(
    String fromAccountId,
    String toAccountId,
    int amountMinor,
  );
  Future<Map<String, Object?>> getAccount(String id);
  Future<int> getCurrentTick();
  Future<int> getDividendTotalMinor(String ticker);
  Future<OrderResult> buy(
    StockDefinition stock,
    int quantity,
    FillCalculator calculator,
  );
  Future<OrderResult> buyForAmount(
    StockDefinition stock,
    int amountMinor,
    FillCalculator calculator,
  );
  Future<OrderResult> sell(
    StockDefinition stock,
    int quantity,
    FillCalculator calculator,
  );
  Future<OrderResult> sellAll(StockDefinition stock, FillCalculator calculator);
  Future<StockPosition?> getPosition(String ticker);
  Future<List<StockDefinition>> getCatalog();
  Future<List<StockQuote>> getQuotes();
  Future<List<StockPosition>> getPositions();
  Future<List<StockCandle>> getCandles(
    String ticker,
    CandleResolution resolution,
  );
  Future<bool> isFavorite(String ticker);
  Future<void> setFavorite(String ticker, bool isFavorite);
}
