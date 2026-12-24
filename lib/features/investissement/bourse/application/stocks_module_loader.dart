import '../application/offline_catchup_service.dart';
import '../application/stock_market_config_loader.dart';
import '../application/stocks_api_impl.dart';
import '../application/stocks_providers.dart';
import '../catalog/catalog_validator.dart';
import '../catalog/stocks_catalog_loader.dart';
import '../data/stocks_repository_impl.dart';

class StocksModuleLoader {
  Future<StocksProviders> load() async {
    final catalog = await const StocksCatalogLoader().load();
    const CatalogValidator().validate(catalog);
    final config = await const StockMarketConfigLoader().load();
    final repository = StocksRepositoryImpl(catalog: catalog, config: config);
    await repository.initializeMarket(config);
    final providers = StocksProviders(
      StocksApiImpl(repository, config: config),
    );
    final catchup = OfflineCatchupService(
      repository: repository,
      config: config,
    );
    await catchup.catchUp(catalog);
    await providers.refresh();
    return providers;
  }
}
