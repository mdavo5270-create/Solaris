import '../../../../core/database/database_constants.dart';
import '../catalog/stock_definition.dart';
import '../contracts/stocks_api.dart';
import '../contracts/stocks_repository.dart';
import '../rules/pricing/stock_market_config.dart';
import 'order_service.dart';

class StocksApiImpl implements StocksApi {
  StocksApiImpl(
    this.repository, {
    StockMarketConfig config = const StockMarketConfig(),
    bool Function()? isCatchingUp,
  }) : orderService = OrderService(
         repository,
         config: config,
         isCatchingUp: isCatchingUp,
       );

  final StocksRepository repository;
  final OrderService orderService;

  @override
  Future<int> getStocksCashMinor() =>
      repository.getCashMinor(DatabaseConstants.accountStocks);

  @override
  Future<int> getCheckingCashMinor() =>
      repository.getCashMinor(DatabaseConstants.accountChecking);

  @override
  Future<bool> depositToStocks(int amountMinor) => repository.transfer(
    DatabaseConstants.accountChecking,
    DatabaseConstants.accountStocks,
    amountMinor,
  );

  @override
  Future<bool> withdrawFromStocks(int amountMinor) => repository.transfer(
    DatabaseConstants.accountStocks,
    DatabaseConstants.accountChecking,
    amountMinor,
  );

  @override
  Future<List<StockQuote>> getQuotes() => repository.getQuotes();

  @override
  Future<List<StockPosition>> getPositions() => repository.getPositions();

  @override
  Future<List<StockCandle>> getCandles(
    String ticker,
    CandleResolution resolution,
  ) => repository.getCandles(ticker, resolution);

  @override
  Future<bool> isFavorite(String ticker) => repository.isFavorite(ticker);

  @override
  Future<void> setFavorite(String ticker, bool isFavorite) =>
      repository.setFavorite(ticker, isFavorite);

  @override
  Future<int> advanceMarket() => repository.advanceMarket(DateTime.now());

  @override
  Future<OrderResult> buy(StockDefinition stock, int quantity) =>
      orderService.buy(stock, quantity);

  @override
  Future<OrderResult> buyForAmount(StockDefinition stock, int amountMinor) =>
      orderService.buyForAmount(stock, amountMinor);

  @override
  Future<OrderResult> sell(StockDefinition stock, int quantity) =>
      orderService.sell(stock, quantity);

  @override
  Future<OrderResult> sellAll(StockDefinition stock) =>
      orderService.sellAll(stock);
}
