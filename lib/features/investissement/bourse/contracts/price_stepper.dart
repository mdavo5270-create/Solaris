import '../catalog/stock_definition.dart';

abstract class PriceStepper {
  int nextPrice({
    required StockDefinition stock,
    required int currentPriceMinor,
    required int tick,
    required int seed,
    required MacroRegime regime,
  });
}
