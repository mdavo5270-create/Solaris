import '../../catalog/stock_definition.dart';
import 'brokerage_fees.dart';
import 'slippage_calculator.dart';
import 'spread_calculator.dart';
import '../market/order_book.dart';
import '../pricing/stock_market_config.dart';

class FillResult {
  const FillResult({
    required this.quantity,
    required this.unitMinor,
    required this.feesMinor,
  });
  final int quantity;
  final int unitMinor;
  final int feesMinor;

  int get grossMinor =>
      (BigInt.from(quantity) * BigInt.from(unitMinor)).toInt();
  int get totalMinor =>
      (BigInt.from(grossMinor) + BigInt.from(feesMinor)).toInt();
}

class FillCalculator {
  const FillCalculator({this.config = const StockMarketConfig()});

  final StockMarketConfig config;

  /// Avec un [book], l'ordre consomme ses niveaux. Le prix unitaire est la
  /// moyenne arrondie contre le joueur (au centime).
  FillResult _walk(OrderBook book, bool isBuy, int quantity, int consumed) {
    final walk = book.walk(buy: isBuy, shares: quantity, consumed: consumed);
    var unit = quantity <= 0
        ? (isBuy ? book.asks : book.bids).first.priceMinor
        : isBuy
        ? (walk.grossMinor + quantity - 1) ~/ quantity
        : walk.grossMinor ~/ quantity;
    if (unit < 1) unit = 1;
    final gross = BigInt.from(quantity) * BigInt.from(unit);
    return FillResult(
      quantity: quantity,
      unitMinor: unit,
      feesMinor: BrokerageFees(config: config).calculate(gross.toInt()),
    );
  }

  FillResult buy({
    required StockDefinition stock,
    required int midMinor,
    required int quantity,
    OrderBook? book,
    int consumed = 0,
  }) {
    if (book != null) return _walk(book, true, quantity, consumed);
    final spread = const SpreadCalculator().buySpreadMinor(stock, midMinor);
    final base = (BigInt.from(midMinor) + BigInt.from(spread)).toInt();
    final unit = const SlippageCalculator().apply(
      stock: stock,
      baseMinor: base,
      quantity: quantity,
    );
    final gross = BigInt.from(quantity) * BigInt.from(unit);
    return FillResult(
      quantity: quantity,
      unitMinor: unit,
      feesMinor: BrokerageFees(config: config).calculate(gross.toInt()),
    );
  }

  FillResult sell({
    required StockDefinition stock,
    required int midMinor,
    required int quantity,
    OrderBook? book,
    int consumed = 0,
  }) {
    if (book != null) return _walk(book, false, quantity, consumed);
    final spread = const SpreadCalculator().sellSpreadMinor(stock, midMinor);
    final base = (BigInt.from(midMinor) - BigInt.from(spread)).toInt();
    final unit = const SlippageCalculator().apply(
      stock: stock,
      baseMinor: base,
      quantity: quantity,
      isBuy: false,
    );
    final gross = BigInt.from(quantity) * BigInt.from(unit);
    return FillResult(
      quantity: quantity,
      unitMinor: unit,
      feesMinor: BrokerageFees(config: config).calculate(gross.toInt()),
    );
  }
}
