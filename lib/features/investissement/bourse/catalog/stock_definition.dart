enum MarketVolatility { low, medium, high, extreme }

enum MacroRegime { recession, stable, expansion, inflation }

class StockDefinition {
  const StockDefinition({
    required this.ticker,
    required this.name,
    required this.sector,
    required this.initialPriceMinor,
    required this.shares,
    required this.dividendYieldBps,
    required this.betaBps,
    required this.volatility,
    required this.growth,
  });

  final String ticker;
  final String name;
  final String sector;
  final int initialPriceMinor;
  final int shares;
  final int dividendYieldBps;
  final int betaBps;
  final MarketVolatility volatility;
  final bool growth;

  factory StockDefinition.fromJson(Map<String, dynamic> json) {
    return StockDefinition(
      ticker: json['ticker'] as String,
      name: json['name'] as String,
      sector: json['sector'] as String,
      initialPriceMinor: (json['initialPriceMinor'] as num).toInt(),
      shares: (json['shares'] as num).toInt(),
      dividendYieldBps: (json['dividendYieldBps'] as num).toInt(),
      betaBps: (json['betaBps'] as num).toInt(),
      volatility: MarketVolatility.values.byName(json['volatility'] as String),
      growth: json['growth'] as bool,
    );
  }
}
