import '../../catalog/stock_definition.dart';
import 'brokerage_fees.dart';
import 'slippage_calculator.dart';
import 'spread_calculator.dart';

class FillResult {
  const FillResult({
    required this.quantity,
    required this.unitMinor,
    required this.feesMinor,
  });
  final int quantity;
  final int unitMinor;
  final int feesMinor;

  int get grossMinor => quantity * unitMinor;
  int get totalMinor => grossMinor + feesMinor;
}

class FillCalculator {
  const FillCalculator();

  FillResult buy({
    required StockDefinition stock,
    required int midMinor,
    required int quantity,
  }) {
    final spread = const SpreadCalculator().buySpreadMinor(stock, midMinor);
    final base = midMinor + spread;
    final unit = const SlippageCalculator().apply(
      stock: stock,
      baseMinor: base,
      quantity: quantity,
    );
    final gross = quantity * unit;
    return FillResult(
      quantity: quantity,
      unitMinor: unit,
      feesMinor: const BrokerageFees().calculate(gross),
    );
  }

  FillResult sell({
    required StockDefinition stock,
    required int midMinor,
    required int quantity,
  }) {
    final spread = const SpreadCalculator().sellSpreadMinor(stock, midMinor);
    final base = midMinor - spread;
    final unit = const SlippageCalculator().apply(
      stock: stock,
      baseMinor: base,
      quantity: quantity,
    );
    final gross = quantity * unit;
    return FillResult(
      quantity: quantity,
      unitMinor: unit,
      feesMinor: const BrokerageFees().calculate(gross),
    );
  }
}
