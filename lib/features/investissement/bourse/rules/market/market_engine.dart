import '../../catalog/stock_definition.dart';
import '../pricing/stock_market_config.dart';
import 'int_math.dart';
import 'macro_model.dart';
import 'market_events.dart';
import 'market_random.dart';
import 'market_session.dart';

/// État d'une action entre deux ticks.
class AssetState {
  AssetState({
    required this.priceMinor,
    required this.fundamentalMinor,
    required this.emaFastX100,
    required this.emaSlowX100,
    required this.shockBps,
    required this.dividendYieldBps,
    required this.epsMinor,
    this.volatilityBps = 0,
  });

  int priceMinor;
  int fundamentalMinor;

  /// Moyennes mobiles exponentielles 20 et 50 ticks (× 100).
  int emaFastX100;
  int emaSlowX100;

  /// Impact restant des ordres du joueur, absorbé par quarts.
  int shockBps;
  int dividendYieldBps;

  /// Bénéfice annuel par action.
  int epsMinor;
  int volatilityBps;
}

/// Contexte commun à toutes les actions pour un tick.
class TickContext {
  const TickContext({
    required this.tick,
    required this.regime,
    required this.session,
    required this.marketMoveBps,
    required this.sectorMoveBps,
    required this.events,
  });

  final int tick;
  final MarketRegime regime;
  final TradingSession session;
  final int marketMoveBps;
  final Map<String, int> sectorMoveBps;
  final List<MarketEvent> events;
}

/// Moteur inspiré d'ABIDES : trois familles d'agents agrégées (valeur,
/// momentum, liquidité) autour d'une valeur fondamentale.
class MarketEngine {
  MarketEngine({
    required this.seed,
    required this.catalog,
    this.config = const StockMarketConfig(),
  }) : events = MarketEventGenerator(seed, catalog),
       _keys = {for (final s in catalog) s.ticker: MarketRandom.key(s.ticker)},
       _sectorKeys = {
         for (final s in catalog)
           s.sectorGroup: MarketRandom.key('sector:${s.sectorGroup}'),
       };

  final int seed;
  final List<StockDefinition> catalog;
  final StockMarketConfig config;
  final MarketEventGenerator events;
  final Map<String, int> _keys;
  final Map<String, int> _sectorKeys;
  static final _marketKey = MarketRandom.key('market');

  int get ticksPerDay => 24 * 3600 ~/ config.tickSeconds;

  static int basePer(StockDefinition stock) => stock.growth ? 28 : 15;

  AssetState initialState(StockDefinition stock, int priceMinor) => AssetState(
    priceMinor: priceMinor,
    fundamentalMinor: priceMinor,
    emaFastX100: priceMinor * 100,
    emaSlowX100: priceMinor * 100,
    shockBps: 0,
    dividendYieldBps: stock.dividendYieldBps,
    epsMinor: stock.initialPriceMinor ~/ basePer(stock),
  );

  TickContext context(int tick) {
    final regime = MacroModel.regimeAt(seed, tick, config.macroRegimeTicks);
    final session = TradingSession.at(tick, ticksPerDay);
    final scale = regime.volatilityPct * session.volatilityPct;
    return TickContext(
      tick: tick,
      regime: regime,
      session: session,
      marketMoveBps:
          MarketRandom.signed(seed, _marketKey, tick) * 7 * scale ~/ 100000000,
      sectorMoveBps: {
        for (final entry in _sectorKeys.entries)
          entry.key:
              MarketRandom.signed(seed, entry.value, tick) *
              12 *
              scale ~/
              100000000,
      },
      events: events.at(tick),
    );
  }

  /// Applique les annonces du tick à une action.
  void applyEvents(StockDefinition stock, AssetState state, TickContext ctx) {
    for (final event in ctx.events) {
      final direct = event.ticker == stock.ticker;
      final sector =
          event.ticker == null && event.sectorGroup == stock.sectorGroup;
      final macro = event.type == MarketEventType.macroShock;
      if (!direct && !sector && !macro) continue;
      var severity = event.severityBps;
      if (macro) severity = severity * stock.betaBps ~/ 100;
      // La nouvelle est intégrée d'un coup, comme un écart de cours : étalée
      // sur plusieurs ticks, elle offrirait un gain certain au joueur. Les
      // moyennes et la valeur suivent pour ne pas créer de fausse tendance.
      int jump(int value) => value + mulDiv(value, severity, 10000);
      state
        ..priceMinor = _positive(jump(state.priceMinor))
        ..fundamentalMinor = _positive(jump(state.fundamentalMinor))
        ..emaFastX100 = jump(state.emaFastX100)
        ..emaSlowX100 = jump(state.emaSlowX100);
      switch (event.type) {
        case MarketEventType.earningsBeat:
        case MarketEventType.earningsMiss:
          state.epsMinor = _positive(
            state.epsMinor + mulDiv(state.epsMinor, severity * 2, 10000),
          );
        case MarketEventType.dividendHike:
          state.dividendYieldBps = clampInt(
            state.dividendYieldBps * 110 ~/ 100,
            0,
            1500,
          );
        case MarketEventType.dividendCut:
          state.dividendYieldBps = state.dividendYieldBps * 85 ~/ 100;
        default:
          break;
      }
    }
  }

  static int _positive(int value) => value < 1 ? 1 : value;

  /// Calcule le nouveau cours (hors détachement de dividende).
  int step(StockDefinition stock, AssetState state, TickContext ctx) {
    // Peut modifier le cours : à lire ensuite seulement.
    applyEvents(stock, state, ctx);
    final key = _keys[stock.ticker]!;
    final price = state.priceMinor;

    final volatilityClass = switch (stock.volatility) {
      MarketVolatility.low => 0,
      MarketVolatility.medium => 6,
      MarketVolatility.high => 14,
      MarketVolatility.extreme => 28,
    };
    final volatility =
        (config.baseVolatilityBps +
            stock.betaBps * config.betaVolatilityScale ~/ 100 +
            volatilityClass) *
        ctx.regime.volatilityPct *
        ctx.session.volatilityPct ~/
        10000;
    state.volatilityBps = volatility;

    // Valeur fondamentale : dérive macro, croissance et léger rappel long terme.
    final anchorGapPpm = clampInt(
      mulDiv(
        stock.initialPriceMinor - state.fundamentalMinor,
        1000000,
        state.fundamentalMinor,
      ),
      -1000000,
      1000000,
    );
    final driftPpm =
        ctx.regime.driftPpm + (stock.growth ? 2 : 0) + anchorGapPpm ~/ 20000;
    state.fundamentalMinor = _positive(
      state.fundamentalMinor +
          mulDiv(state.fundamentalMinor, driftPpm, 1000000),
    );

    // Agents Valeur : d'autant plus actifs que l'écart est grand.
    final gapBps = clampInt(
      mulDiv(state.fundamentalMinor - price, 10000, price),
      -20000,
      20000,
    );
    var value = gapBps ~/ 250;
    if (gapBps.abs() > 800) value += gapBps ~/ 150;

    // Agents Momentum : suivent l'écart entre les moyennes 20 et 50.
    final trendBps = mulDiv(
      state.emaFastX100 - state.emaSlowX100,
      10000,
      state.emaSlowX100 < 1 ? 1 : state.emaSlowX100,
    );
    final momentum = clampInt(trendBps ~/ 40, -12, 12);

    // Agents Liquidité : bruit de microstructure, plus ample en séance active.
    final noise =
        MarketRandom.signed(seed, key, ctx.tick) * volatility ~/ 10000;
    final common =
        ctx.marketMoveBps * stock.betaBps ~/ 100 +
        (ctx.sectorMoveBps[stock.sectorGroup] ?? 0) * 60 ~/ 100;

    final absorbed = state.shockBps.abs() < 4
        ? state.shockBps
        : state.shockBps ~/ 4;
    state.shockBps -= absorbed;
    // L'effet des ordres du joueur ne doit pas alimenter les agents momentum.
    state
      ..emaFastX100 += mulDiv(state.emaFastX100, absorbed, 10000)
      ..emaSlowX100 += mulDiv(state.emaSlowX100, absorbed, 10000);

    final move = clampInt(
      noise + common + value + momentum + absorbed,
      -config.maxPriceMoveBps,
      config.maxPriceMoveBps,
    );
    // L'arrondi vers zéro est compensé par un centime aléatoire.
    var next = price + mulDiv(price, move, 10000);
    if (next == price && move != 0) next += move > 0 ? 1 : -1;
    return _positive(next);
  }

  void updateAverages(AssetState state) {
    final x100 = state.priceMinor * 100;
    state.emaFastX100 += (x100 - state.emaFastX100) * 2 ~/ 21;
    state.emaSlowX100 += (x100 - state.emaSlowX100) * 2 ~/ 51;
  }

  /// Volume d'un tick : flottant, séance et pic sur annonce.
  int tickVolume(StockDefinition stock, TickContext ctx, int salt) {
    final key = _keys[stock.ticker]!;
    final draw = 1 + MarketRandom.next(seed, key, ctx.tick, salt) % 10;
    final spike =
        ctx.events.any(
          (e) =>
              e.ticker == stock.ticker ||
              (e.ticker == null && e.sectorGroup == stock.sectorGroup),
        )
        ? 6
        : 1;
    final volume = mulDiv(
      stock.floatShares,
      draw * ctx.session.volumePct * spike,
      10000000,
    );
    return volume < 1 ? 1 : volume;
  }

  int wickBps(StockDefinition stock, int tick, int salt) =>
      1 + MarketRandom.next(seed, _keys[stock.ticker]!, tick, salt) % 30;
}
