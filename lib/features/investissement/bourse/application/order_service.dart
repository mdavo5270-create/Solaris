import '../catalog/stock_definition.dart';
import '../contracts/stocks_api.dart';
import '../contracts/stocks_repository.dart';
import '../rules/execution/fill_calculator.dart';
import '../rules/pricing/stock_market_config.dart';

class OrderService {
  OrderService(
    this.repository, {
    StockMarketConfig config = const StockMarketConfig(),
    bool Function()? isCatchingUp,
  }) : _fillCalculator = FillCalculator(config: config),
       _isCatchingUp = isCatchingUp ?? _never;

  final StocksRepository repository;
  final FillCalculator _fillCalculator;
  final bool Function() _isCatchingUp;

  static bool _never() => false;

  /// Aucun ordre ne doit s'exécuter sur un prix en cours de rattrapage.
  Future<OrderResult> _guard(Future<OrderResult> Function() order) async =>
      _isCatchingUp() ? OrderResult.marketUpdating : order();

  Future<OrderResult> buy(StockDefinition stock, int quantity) =>
      _guard(() => repository.buy(stock, quantity, _fillCalculator));

  Future<OrderResult> buyForAmount(StockDefinition stock, int amountMinor) =>
      _guard(
        () => repository.buyForAmount(stock, amountMinor, _fillCalculator),
      );

  Future<OrderResult> sell(StockDefinition stock, int quantity) =>
      _guard(() => repository.sell(stock, quantity, _fillCalculator));

  Future<OrderResult> sellAll(StockDefinition stock) =>
      _guard(() => repository.sellAll(stock, _fillCalculator));
}
