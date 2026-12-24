import '../catalog/stock_definition.dart';
import '../contracts/stocks_api.dart';
import '../contracts/stocks_repository.dart';
import '../rules/execution/fill_calculator.dart';
import '../rules/pricing/stock_market_config.dart';

class OrderService {
  OrderService(
    this.repository, {
    StockMarketConfig config = const StockMarketConfig(),
  }) : _fillCalculator = FillCalculator(config: config);

  final StocksRepository repository;
  final FillCalculator _fillCalculator;

  Future<OrderResult> buy(StockDefinition stock, int quantity) =>
      repository.buy(stock, quantity, _fillCalculator);

  Future<OrderResult> buyForAmount(StockDefinition stock, int amountMinor) =>
      repository.buyForAmount(stock, amountMinor, _fillCalculator);

  Future<OrderResult> sell(StockDefinition stock, int quantity) =>
      repository.sell(stock, quantity, _fillCalculator);

  Future<OrderResult> sellAll(StockDefinition stock) =>
      repository.sellAll(stock, _fillCalculator);
}
