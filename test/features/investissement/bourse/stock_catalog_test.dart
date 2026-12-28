import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/investissement/bourse/catalog/stock_definition.dart';
import 'package:solaris/features/investissement/bourse/catalog/stocks_catalog_loader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'stock catalog applies the configured float ratio by volatility',
    () async {
      final stocks = await const StocksCatalogLoader().load();
      const ratios = {
        MarketVolatility.low: 45,
        MarketVolatility.medium: 35,
        MarketVolatility.high: 30,
        MarketVolatility.extreme: 20,
      };

      expect(stocks, hasLength(100));
      // La règle de flottant d'origine concerne les 60 actions historiques.
      for (final stock in stocks.take(60)) {
        expect(
          stock.floatShares,
          stock.totalShares * ratios[stock.volatility]! ~/ 100,
          reason: stock.ticker,
        );
      }
    },
  );
}
