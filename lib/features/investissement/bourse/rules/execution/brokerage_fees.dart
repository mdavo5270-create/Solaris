import '../pricing/stock_market_config.dart';

class BrokerageFees {
  const BrokerageFees({this.config = const StockMarketConfig()});

  final StockMarketConfig config;

  int calculate(int grossMinor) {
    final percentage = grossMinor * config.brokerageFeeBps ~/ 10000;
    return percentage < config.brokerageMinimumMinor
        ? config.brokerageMinimumMinor
        : percentage;
  }
}
