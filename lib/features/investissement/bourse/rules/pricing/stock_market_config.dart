class StockMarketConfig {
  static const defaultTickSeconds = 50;

  const StockMarketConfig({
    this.tickSeconds = defaultTickSeconds,
    this.offlineCatchUpMaxTicks = 360,
    this.macroRegimeTicks = 2880,
    this.maxPriceMoveBps = 500,
    this.baseVolatilityBps = 20,
    this.betaVolatilityScale = 10,
    this.meanReversionBps = 4,
    this.rareJumpChancePerMillion = 500,
    this.rareJumpMinBps = 100,
    this.rareJumpMaxBps = 300,
    this.brokerageFeeBps = 20,
    this.brokerageFixedMinor = 100,
    this.initialHistoryDays = 730,
    this.retention5m = 288,
    this.retention1h = 720,
    this.retention1d = 730,
  });

  final int tickSeconds;
  final int offlineCatchUpMaxTicks;
  final int macroRegimeTicks;
  final int maxPriceMoveBps;
  final int baseVolatilityBps;
  final int betaVolatilityScale;
  final int meanReversionBps;
  final int rareJumpChancePerMillion;
  final int rareJumpMinBps;
  final int rareJumpMaxBps;
  final int brokerageFeeBps;
  final int brokerageFixedMinor;
  final int initialHistoryDays;
  final int retention5m;
  final int retention1h;
  final int retention1d;

  factory StockMarketConfig.fromJson(Map<String, dynamic> json) {
    if (json['schemaVersion'] != 1) {
      throw const FormatException(
        'Version de configuration de marché invalide.',
      );
    }
    final retention = json['candlesRetention'];
    if (retention is! Map<String, dynamic>) {
      throw const FormatException('Rétention des bougies invalide.');
    }
    final config = StockMarketConfig(
      tickSeconds: _positiveInt(json, 'tickSeconds'),
      offlineCatchUpMaxTicks: _positiveInt(json, 'offlineCatchUpMaxTicks'),
      macroRegimeTicks: _positiveInt(json, 'macroRegimeTicks'),
      maxPriceMoveBps: _positiveInt(json, 'maxPriceMoveBps'),
      baseVolatilityBps: _positiveInt(json, 'baseVolatilityBps'),
      betaVolatilityScale: _positiveInt(json, 'betaVolatilityScale'),
      meanReversionBps: _positiveInt(json, 'meanReversionBps'),
      rareJumpChancePerMillion: _nonnegativeInt(
        json,
        'rareJumpChancePerMillion',
      ),
      rareJumpMinBps: _positiveInt(json, 'rareJumpMinBps'),
      rareJumpMaxBps: _positiveInt(json, 'rareJumpMaxBps'),
      brokerageFeeBps: _nonnegativeInt(json, 'brokerageFeeBps'),
      brokerageFixedMinor: _nonnegativeInt(json, 'brokerageFixedMinor'),
      initialHistoryDays: _positiveInt(json, 'initialHistoryDays'),
      retention5m: _positiveInt(retention, '5m'),
      retention1h: _positiveInt(retention, '1h'),
      retention1d: _positiveInt(retention, '1d'),
    );
    if (config.rareJumpMinBps > config.rareJumpMaxBps ||
        config.rareJumpChancePerMillion > 1000000) {
      throw const FormatException('Bornes de volatilité invalides.');
    }
    return config;
  }

  static int _positiveInt(Map<String, dynamic> source, String key) {
    final value = source[key];
    if (value is! int || value <= 0) {
      throw FormatException('La valeur $key doit être un entier positif.');
    }
    return value;
  }

  static int _nonnegativeInt(Map<String, dynamic> source, String key) {
    final value = source[key];
    if (value is! int || value < 0) {
      throw FormatException(
        'La valeur $key doit être un entier positif ou nul.',
      );
    }
    return value;
  }
}
