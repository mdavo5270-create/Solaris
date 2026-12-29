import '../contracts/stocks_api.dart';
import '../contracts/trading_api.dart';
import '../data/trading_dao.dart';
import '../rules/analysis/indicators.dart';
import '../rules/market/order_book.dart';
import 'stocks_api_impl.dart';

/// API de l'application : comptant immédiat + trading avancé.
class AdvancedStocksApi extends StocksApiImpl implements TradingApi {
  AdvancedStocksApi(
    super.repository, {
    required this.trading,
    super.config,
    super.isCatchingUp,
  }) : _isLocked = isCatchingUp ?? _never;

  final TradingDao trading;
  final bool Function() _isLocked;

  static bool _never() => false;

  @override
  Future<OrderPreview> preview(OrderRequest request) =>
      trading.preview(request);

  @override
  Future<int> maxQuantity(OrderRequest request, {int? budgetMinor}) =>
      trading.maxQuantity(request, budgetMinor: budgetMinor);

  @override
  Future<OrderResult> placeOrder(OrderRequest request) async =>
      _isLocked() ? OrderResult.marketUpdating : trading.placeOrder(request);

  @override
  Future<bool> cancelOrder(int id) async =>
      !_isLocked() && await trading.cancelOrder(id);

  @override
  Future<List<StockOrder>> getOrders() => trading.getOrders();

  @override
  Future<OrderBook> getOrderBook(String ticker) => trading.getOrderBook(ticker);

  @override
  Future<List<MarketNews>> getNews({
    String? ticker,
    String? sectorGroup,
    int limit = 40,
  }) => trading.getNews(ticker: ticker, sectorGroup: sectorGroup, limit: limit);

  @override
  Future<MarketOverview> getOverview() => trading.getOverview();

  @override
  Future<Fundamentals> getFundamentals(String ticker) =>
      trading.getFundamentals(ticker);
}
