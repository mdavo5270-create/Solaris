import '../application/market_calendar_impl.dart';
import '../application/offline_catchup_service.dart';
import '../application/stocks_api_impl.dart';
import '../application/stocks_providers.dart';
import '../catalog/catalog_validator.dart';
import '../catalog/stocks_catalog_loader.dart';
import '../data/stocks_repository_impl.dart';

class StocksModuleLoader {
  Future<StocksProviders> load() async {
    final catalog = await const StocksCatalogLoader().load();
    const CatalogValidator().validate(catalog);
    final repository = StocksRepositoryImpl(catalog: catalog);
    final providers = StocksProviders(StocksApiImpl(repository));
    final catchup = OfflineCatchupService(
      repository: repository,
      calendar: MarketCalendarImpl(),
    );
    await catchup.catchUp(catalog);
    await providers.refresh();
    return providers;
  }
}
