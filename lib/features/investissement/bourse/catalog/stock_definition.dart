enum MarketVolatility { low, medium, high, extreme }

enum MacroRegime { recession, stable, expansion, inflation }

class StockDefinition {
  const StockDefinition({
    required this.ticker,
    required this.name,
    required this.sector,
    required this.initialPriceMinor,
    required this.totalShares,
    required this.floatShares,
    required this.dividendYieldBps,
    required this.betaBps,
    required this.volatility,
    required this.growth,
    this.sectorGroup = '',
  });

  final String ticker;
  final String name;
  final String sector;
  final int initialPriceMinor;
  final int totalShares;
  final int floatShares;
  final int dividendYieldBps;
  final int betaBps;
  final MarketVolatility volatility;
  final bool growth;

  /// Grand secteur (10 groupes), [sector] restant la sous-industrie.
  final String sectorGroup;

  factory StockDefinition.fromJson(Map<String, dynamic> json) {
    return StockDefinition(
      ticker: json['ticker'] as String,
      name: json['name'] as String,
      sector: json['sector'] as String,
      initialPriceMinor: (json['initialPriceMinor'] as num).toInt(),
      totalShares: (json['totalShares'] as num).toInt(),
      floatShares: (json['floatShares'] as num).toInt(),
      dividendYieldBps: (json['dividendYieldBps'] as num).toInt(),
      betaBps: (json['betaBps'] as num).toInt(),
      volatility: MarketVolatility.values.byName(json['volatility'] as String),
      growth: json['growth'] as bool,
      sectorGroup: json['sectorGroup'] as String? ?? '',
    );
  }
}
