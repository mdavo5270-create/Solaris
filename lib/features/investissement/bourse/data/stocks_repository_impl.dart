import '../catalog/stock_definition.dart';
import '../contracts/stocks_api.dart';
import '../contracts/stocks_repository.dart';
import '../rules/execution/fill_calculator.dart';
import '../rules/pricing/stock_market_config.dart';
import 'stocks_dao.dart';

class StocksRepositoryImpl implements StocksRepository {
  StocksRepositoryImpl({
    required this.catalog,
    required this.config,
    StocksDao? dao,
  }) : dao = dao ?? StocksDao();

  final StocksDao dao;
  final List<StockDefinition> catalog;
  final StockMarketConfig config;

  @override
  Future<void> initializeMarket(StockMarketConfig config) =>
      dao.initializeMarket(catalog, config);

  @override
  Future<int> catchUp(StockMarketConfig config, DateTime now) =>
      dao.catchUp(catalog, config, now);

  @override
  Future<int> advanceMarket(DateTime now) => dao.catchUp(catalog, config, now);

  @override
  Future<int> getCashMinor(String accountId) => dao.getCashMinor(accountId);

  @override
  Future<bool> transfer(
    String fromAccountId,
    String toAccountId,
    int amountMinor,
  ) => dao.transfer(fromAccountId, toAccountId, amountMinor);

  @override
  Future<Map<String, Object?>> getAccount(String id) => dao.getAccount(id);

  @override
  Future<int> getCurrentTick() => dao.getCurrentTick();

  @override
  Future<int> getDividendTotalMinor(String ticker) =>
      dao.getDividendTotalMinor(ticker);

  @override
  Future<OrderResult> buy(
    StockDefinition stock,
    int quantity,
    FillCalculator calculator,
  ) => dao.buy(stock, quantity, calculator);

  @override
  Future<OrderResult> buyForAmount(
    StockDefinition stock,
    int amountMinor,
    FillCalculator calculator,
  ) => dao.buyForAmount(stock, amountMinor, calculator);

  @override
  Future<OrderResult> sell(
    StockDefinition stock,
    int quantity,
    FillCalculator calculator,
  ) => dao.sell(stock, quantity, calculator);

  @override
  Future<OrderResult> sellAll(
    StockDefinition stock,
    FillCalculator calculator,
  ) => dao.sellAll(stock, calculator);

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
  Future<List<StockDefinition>> getCatalog() async => catalog;

  @override
  Future<List<StockQuote>> getQuotes() async {
    final prices = await dao.getMarketPrices(catalog, config);
    final availableShares = await dao.getAvailableShares();
    final holdingMarkers = await dao.getHoldingMarkers(catalog);
    final currentTick = await dao.getCurrentTick();
    final ticksPerDay = 24 * 3600 ~/ config.tickSeconds;
    final openingPrices = await dao.getClosestCandleClosePrices(
      '5m',
      currentTick - ticksPerDay,
    );
    return [
      for (final stock in catalog)
        StockQuote(
          stock: stock,
          priceMinor: prices[stock.ticker] ?? stock.initialPriceMinor,
          change24hBps: _change24hBps(
            prices[stock.ticker] ?? stock.initialPriceMinor,
            openingPrices[stock.ticker],
          ),
          availableShares: availableShares[stock.ticker] ?? 0,
          holdingTarget: holdingMarkers.targets.contains(stock.ticker),
          sealedByHolding: holdingMarkers.sealed.contains(stock.ticker),
        ),
    ];
  }

  @override
  Future<List<StockPosition>> getPositions() async {
    final positions = <StockPosition>[];
    final rows = await dao.getPositionRows();
    final stocksByTicker = {for (final stock in catalog) stock.ticker: stock};
    for (final row in rows) {
      final stock = stocksByTicker[row['ticker']];
      final quantity = row['quantity'] as int;
      if (stock != null && quantity > 0) {
        positions.add(
          StockPosition(
            stock: stock,
            quantity: quantity,
            averageCostMinor: row['average_cost_minor'] as int,
          ),
        );
      }
    }
    return positions;
  }

  @override
  Future<List<StockCandle>> getCandles(
    String ticker,
    CandleResolution resolution,
  ) async {
    final stock = catalog.firstWhere((item) => item.ticker == ticker);
    await dao.ensureCandleHistory(stock, config, resolution);
    return dao.getCandles(ticker, resolution);
  }

  @override
  Future<bool> isFavorite(String ticker) => dao.isFavorite(ticker);

  @override
  Future<void> setFavorite(String ticker, bool isFavorite) =>
      dao.setFavorite(ticker, isFavorite);

  int _change24hBps(int currentPrice, int? openingPrice) {
    if (openingPrice == null || openingPrice <= 0) return 0;
    return ((BigInt.from(currentPrice) - BigInt.from(openingPrice)) *
            BigInt.from(10000) ~/
            BigInt.from(openingPrice))
        .toInt();
  }
}
