import '../application/stock_market_config_loader.dart';
import '../application/advanced_stocks_api.dart';
import '../application/stocks_providers.dart';
import '../catalog/catalog_validator.dart';
import '../catalog/stocks_catalog_loader.dart';
import '../data/stocks_repository_impl.dart';
import '../data/trading_dao.dart';

class StocksModuleLoader {
  Future<StocksProviders> load() async {
    final catalog = await const StocksCatalogLoader().load();
    const CatalogValidator().validate(catalog);
    final config = await const StockMarketConfigLoader().load();
    final repository = StocksRepositoryImpl(catalog: catalog, config: config);
    await repository.initializeMarket(config);
    // Derniers prix connus uniquement : le rattrapage est lancé par le module
    // une fois l'écran prêt à s'afficher.
    late final StocksProviders providers;
    providers = StocksProviders(
      AdvancedStocksApi(
        repository,
        trading: TradingDao(catalog: catalog, config: config),
        config: config,
        isCatchingUp: () => providers.isCatchingUp,
      ),
      catchUpPending: true,
    );
    await providers.refresh();
    return providers;
  }
}
