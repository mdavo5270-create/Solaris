import 'stock_definition.dart';

class CatalogValidator {
  const CatalogValidator();

  void validate(List<StockDefinition> stocks) {
    if (stocks.length != 60) {
      throw FormatException('Expected 60 stocks, got ${stocks.length}');
    }
    final tickers = <String>{};
    for (final stock in stocks) {
      if (stock.ticker.isEmpty || stock.ticker.length > 6) {
        throw FormatException('Invalid ticker: ${stock.ticker}');
      }
      if (!tickers.add(stock.ticker)) {
        throw FormatException('Duplicate ticker: ${stock.ticker}');
      }
      if (stock.initialPriceMinor < 1 ||
          stock.totalShares < 1 ||
          stock.floatShares < 1 ||
          stock.floatShares > stock.totalShares ||
          stock.dividendYieldBps < 0 ||
          stock.betaBps < 1) {
        throw FormatException('Invalid bounds for ${stock.ticker}');
      }
    }
  }
}
