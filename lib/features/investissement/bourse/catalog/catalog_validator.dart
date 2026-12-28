import 'stock_definition.dart';

class CatalogValidator {
  const CatalogValidator();

  static const expectedCount = 100;

  static const sectorGroups = <String>[
    'Technologie',
    'Finance',
    'Énergie',
    'Santé',
    'Industrie',
    'Consommation',
    'Mobilité',
    'Médias & Télécoms',
    'Immobilier',
    'Matières Premières',
  ];

  void validate(List<StockDefinition> stocks) {
    if (stocks.length != expectedCount) {
      throw FormatException(
        'Expected $expectedCount stocks, got ${stocks.length}',
      );
    }
    final tickers = <String>{};
    for (final stock in stocks) {
      if (stock.ticker.isEmpty || stock.ticker.length > 6) {
        throw FormatException('Invalid ticker: ${stock.ticker}');
      }
      if (!tickers.add(stock.ticker)) {
        throw FormatException('Duplicate ticker: ${stock.ticker}');
      }
      if (stock.name.isEmpty || stock.sector.isEmpty) {
        throw FormatException('Missing label for ${stock.ticker}');
      }
      if (!sectorGroups.contains(stock.sectorGroup)) {
        throw FormatException('Invalid sectorGroup for ${stock.ticker}');
      }
      if (stock.initialPriceMinor < 1 ||
          stock.totalShares < 1 ||
          stock.floatShares < 1 ||
          stock.floatShares > stock.totalShares ||
          stock.dividendYieldBps < 0 ||
          stock.dividendYieldBps > 2000 ||
          stock.betaBps < 1) {
        throw FormatException('Invalid bounds for ${stock.ticker}');
      }
    }
  }
}
