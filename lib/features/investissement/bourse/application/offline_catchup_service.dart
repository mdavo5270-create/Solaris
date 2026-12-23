import '../catalog/stock_definition.dart';
import '../contracts/stocks_repository.dart';
import '../rules/pricing/stock_market_config.dart';

class OfflineCatchupService {
  OfflineCatchupService({
    required this.repository,
    this.config = const StockMarketConfig(),
  });

  final StocksRepository repository;
  final StockMarketConfig config;

  int calculateTicks(DateTime now, DateTime lastTickTime) {
    if (now.isBefore(lastTickTime)) return 0;
    final ticks = now.difference(lastTickTime).inSeconds ~/ config.tickSeconds;
    return ticks > config.offlineCatchUpMaxTicks
        ? config.offlineCatchUpMaxTicks
        : ticks;
  }

  Future<int> catchUp(List<StockDefinition> catalog) async {
    return repository.catchUp(config, DateTime.now());
  }
}
