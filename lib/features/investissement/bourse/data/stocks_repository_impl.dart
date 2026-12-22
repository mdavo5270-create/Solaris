import '../catalog/stock_definition.dart';
import '../contracts/stocks_api.dart';
import '../contracts/stocks_repository.dart';
import 'stocks_dao.dart';

class StocksRepositoryImpl implements StocksRepository {
  StocksRepositoryImpl({
    required this.catalog,
    StocksDao? dao,
  }) : dao = dao ?? StocksDao();

  final StocksDao dao;
  final List<StockDefinition> catalog;

  @override
  Future<List<StockDefinition>> getCatalog() async => catalog;

  @override
  Future<int> getCashMinor(String accountId) =>
      dao.getCashMinor(accountId);

  @override
  Future<bool> transfer(
    String fromAccountId,
    String toAccountId,
    int amountMinor,
  ) =>
      dao.transfer(fromAccountId, toAccountId, amountMinor);

  @override
  Future<bool> debitAccount(String accountId, int amountMinor) =>
      dao.debitAccount(accountId, amountMinor);

  @override
  Future<void> creditAccount(String accountId, int amountMinor) =>
      dao.creditAccount(accountId, amountMinor);

  @override
  Future<void> appendDividend(String ticker, int amountMinor) =>
      dao.appendDividend(ticker, amountMinor);

  @override
  Future<int> getPriceMinor(String ticker) async {
    final price = await dao.getPriceMinor(ticker);
    if (price > 0) return price;
    final stock = catalog.firstWhere((item) => item.ticker == ticker);
    await dao.setPriceMinor(ticker, stock.initialPriceMinor);
    return stock.initialPriceMinor;
  }

  @override
  Future<Map<String, int>> getMarketPrices(
    List<StockDefinition> catalog,
  ) =>
      dao.getMarketPrices(catalog);

  @override
  Future<void> setPriceMinor(String ticker, int priceMinor) =>
      dao.setPriceMinor(ticker, priceMinor);

  @override
  Future<void> setMarketPrices(Map<String, int> prices) =>
      dao.setMarketPrices(prices);

  @override
  Future<void> creditAndAppendDividends(List<DividendCredit> amounts) =>
      dao.creditAndAppendDividends(amounts);

  @override
  Future<StockPosition?> getPosition(String ticker) async {
    final row = await dao.getPositionRow(ticker);
    if (row == null) return null;
    final stock = catalog.firstWhere((item) => item.ticker == ticker);
    return StockPosition(
      stock: stock,
      quantity: row['quantity'] as int,
      averageCostMinor: row['average_cost_minor'] as int,
    );
  }

  @override
  Future<void> savePosition(StockPosition position) => dao.savePosition(
        position.stock.ticker,
        position.quantity,
        position.averageCostMinor,
      );

  @override
  Future<void> appendLedger({
    required String ticker,
    required int quantity,
    required int priceMinor,
    required int feesMinor,
    required OrderSide side,
  }) =>
      dao.appendLedger(
        ticker: ticker,
        quantity: quantity,
        priceMinor: priceMinor,
        feesMinor: feesMinor,
        side: side,
      );

  @override
  Future<List<StockQuote>> getQuotes() async {
    final quotes = <StockQuote>[];
    final prices = await getMarketPrices(catalog);
    for (final stock in catalog) {
      final price = prices[stock.ticker] ?? stock.initialPriceMinor;
      quotes.add(StockQuote(
        stock: stock,
        priceMinor: price,
        change24hBps: 0,
      ));
    }
    return quotes;
  }

  @override
  Future<List<StockPosition>> getPositions() async {
    final positions = <StockPosition>[];
    final rows = await dao.getPositionRows();
    final stocksByTicker = {
      for (final stock in catalog) stock.ticker: stock,
    };
    for (final row in rows) {
      final stock = stocksByTicker[row['ticker']];
      final quantity = row['quantity'] as int;
      if (stock != null && quantity > 0) {
        positions.add(StockPosition(
          stock: stock,
          quantity: quantity,
          averageCostMinor: row['average_cost_minor'] as int,
        ));
      }
    }
    return positions;
  }
}
