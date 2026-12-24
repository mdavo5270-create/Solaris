import '../pricing/stock_market_config.dart';

class BrokerageFees {
  const BrokerageFees({this.config = const StockMarketConfig()});

  final StockMarketConfig config;

  int calculate(int grossMinor) {
    if (grossMinor <= 0) return 0;
    final percentage =
        BigInt.from(grossMinor) *
        BigInt.from(config.brokerageFeeBps) ~/
        BigInt.from(10000);
    return (BigInt.from(config.brokerageFixedMinor) + percentage).toInt();
  }
}
