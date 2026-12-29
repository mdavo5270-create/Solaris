import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/investissement/bourse/catalog/catalog_validator.dart';
import 'package:solaris/features/investissement/bourse/catalog/stock_definition.dart';
import 'package:solaris/features/investissement/bourse/rules/analysis/indicators.dart';
import 'package:solaris/features/investissement/bourse/rules/market/int_math.dart';
import 'package:solaris/features/investissement/bourse/rules/market/macro_model.dart';
import 'package:solaris/features/investissement/bourse/rules/market/market_engine.dart';
import 'package:solaris/features/investissement/bourse/rules/market/market_events.dart';
import 'package:solaris/features/investissement/bourse/rules/market/market_session.dart';
import 'package:solaris/features/investissement/bourse/rules/market/order_book.dart';
import 'package:solaris/features/investissement/bourse/rules/orders/order_rules.dart';
import 'package:solaris/features/investissement/bourse/rules/pricing/stock_market_config.dart';

import 'support/market_fixture.dart';

const _day = 1728;

OrderBook _book(
  StockDefinition stock, {
  int mid = 100000,
  TradingSession session = TradingSession.european,
}) => OrderBook.generate(
  stock: stock,
  midMinor: mid,
  seed: 7,
  tick: 100,
  session: session,
);

StockDefinition _stock(int float) => StockDefinition(
  ticker: 'TEST',
  name: 'Test',
  sector: 'Test',
  sectorGroup: 'Technologie',
  initialPriceMinor: 100000,
  totalShares: float * 2,
  floatShares: float,
  dividendYieldBps: 200,
  betaBps: 100,
  volatility: MarketVolatility.medium,
  growth: false,
);

void main() {
  late List<StockDefinition> catalog;
  setUpAll(() => catalog = realCatalog());

  test('catalogue : 100 actions valides, les 60 premières conservées', () {
    const CatalogValidator().validate(catalog);
    expect(catalog, hasLength(100));
    expect(catalog.map((s) => s.ticker).toSet(), hasLength(100));
    expect(catalog.first.ticker, 'COLV');
    expect(catalog[59].ticker, 'SYNB');
    expect(catalog[60].ticker, 'APXO');
    for (final group in CatalogValidator.sectorGroups) {
      expect(catalog.any((s) => s.sectorGroup == group), isTrue);
    }
  });

  test('même graine : résultats identiques ; autre graine : différents', () {
    List<int> run(int seed) {
      final engine = MarketEngine(seed: seed, catalog: catalog);
      final states = [
        for (final s in catalog) engine.initialState(s, s.initialPriceMinor),
      ];
      for (var tick = 1; tick <= 200; tick++) {
        final context = engine.context(tick);
        for (var i = 0; i < catalog.length; i++) {
          states[i].priceMinor = engine.step(catalog[i], states[i], context);
          engine.updateAverages(states[i]);
        }
      }
      return [for (final state in states) state.priceMinor];
    }

    expect(run(42), run(42));
    expect(run(42) == run(43), isFalse);
    expect(run(42).every((price) => price >= 1), isTrue);
  });

  test('carnet : 5 niveaux ordonnés et écart positif', () {
    final book = _book(_stock(1000000));
    expect(book.bids, hasLength(5));
    expect(book.asks, hasLength(5));
    expect(book.bids.first.priceMinor, lessThan(book.asks.first.priceMinor));
    for (var i = 1; i < 5; i++) {
      expect(book.asks[i].priceMinor, greaterThan(book.asks[i - 1].priceMinor));
      expect(book.bids[i].priceMinor, lessThan(book.bids[i - 1].priceMinor));
    }
    expect(book.spreadBps, greaterThan(0));
    final tiny = _book(_stock(1000000), mid: 3);
    expect(tiny.bids.every((l) => l.priceMinor >= 1), isTrue);
  });

  test('écart plus large la nuit et sur les petites capitalisations', () {
    expect(
      _book(_stock(1000000), session: TradingSession.night).spreadBps,
      greaterThan(
        _book(_stock(1000000), session: TradingSession.american).spreadBps,
      ),
    );
    expect(
      _book(_stock(100000)).spreadBps,
      greaterThan(_book(_stock(5000000)).spreadBps),
    );
  });

  test('impact : croît avec la taille, décroît avec le flottant', () {
    int average(int float, int shares) =>
        _book(_stock(float)).walk(buy: true, shares: shares).grossMinor ~/
        shares;
    expect(average(1000000, 20000), greaterThan(average(1000000, 100)));
    expect(average(100000, 5000), greaterThan(average(5000000, 5000)));
    // Une vente gigantesque ne paie jamais moins d’un centime par part.
    final crash = _book(_stock(1000), mid: 2).walk(buy: false, shares: 1000000);
    expect(crash.grossMinor, greaterThanOrEqualTo(1000000));
  });

  test('les parts déjà consommées renchérissent la suite', () {
    final book = _book(_stock(1000000));
    final first = book.walk(buy: true, shares: 1000);
    final next = book.walk(buy: true, shares: 1000, consumed: 3000);
    expect(next.grossMinor, greaterThan(first.grossMinor));
  });

  test('séances 24/7 et cycle macro dans l’ordre', () {
    expect(TradingSession.at(0, _day), TradingSession.asian);
    expect(TradingSession.at(_day * 8 ~/ 24, _day), TradingSession.european);
    expect(TradingSession.at(_day * 15 ~/ 24, _day), TradingSession.american);
    expect(TradingSession.at(_day * 22 ~/ 24, _day), TradingSession.night);
    final first = MacroModel.regimeAt(9, 0, 2880).index;
    for (var block = 0; block < 10; block++) {
      expect(
        MacroModel.regimeAt(9, block * 2880 + 1, 2880).index,
        (first + block) % MarketRegime.values.length,
      );
    }
  });

  test('les actions d’un même secteur sont corrélées', () {
    final engine = MarketEngine(
      seed: 5,
      catalog: catalog,
      config: const StockMarketConfig(baseVolatilityBps: 8),
    );
    final context = engine.context(123);
    expect(context.sectorMoveBps, hasLength(10));
    var sameSector = 0;
    var total = 0;
    for (var tick = 1; tick <= 500; tick++) {
      final move = engine.context(tick).sectorMoveBps['Finance']!;
      if (move != 0) sameSector++;
      total++;
    }
    // Le facteur commun agit presque à chaque tick.
    expect(sameSector * 100 ~/ total, greaterThan(50));
  });

  test('annonces déterministes avec résultats trimestriels', () {
    final a = MarketEventGenerator(11, catalog);
    final b = MarketEventGenerator(11, catalog);
    final results = <String>{};
    for (var tick = 1; tick <= MarketEventGenerator.quarterTicks; tick++) {
      final events = a.at(tick);
      expect(
        [for (final e in b.at(tick)) e.title],
        [for (final e in events) e.title],
      );
      for (final event in events) {
        if (event.type == MarketEventType.earningsBeat ||
            event.type == MarketEventType.earningsMiss) {
          results.add(event.ticker!);
        }
      }
    }
    expect(results, hasLength(100));
  });

  test('une annonce est intégrée d’un coup, sans dérive exploitable', () {
    final engine = MarketEngine(seed: 7919, catalog: catalog);
    final states = [
      for (final s in catalog) engine.initialState(s, s.initialPriceMinor),
    ];
    final history = <List<int>>[];
    final events = <(int, int, int)>[];
    for (var tick = 1; tick <= 2000; tick++) {
      final context = engine.context(tick);
      for (final e in context.events) {
        if (e.ticker != null && e.severityBps.abs() >= 150) {
          final index = catalog.indexWhere((s) => s.ticker == e.ticker);
          events.add((tick, index, e.severityBps.sign));
        }
      }
      for (var i = 0; i < catalog.length; i++) {
        states[i].priceMinor = engine.step(catalog[i], states[i], context);
        engine.updateAverages(states[i]);
      }
      history.add([for (final s in states) s.priceMinor]);
    }
    var total = 0;
    var count = 0;
    for (final (tick, i, sign) in events) {
      if (tick + 40 > 2000) continue;
      final entry = history[tick - 1][i];
      total += sign * ((history[tick + 39][i] - entry) * 10000 ~/ entry);
      count++;
    }
    expect(count, greaterThan(100));
    // Bien moins que les frais d’un aller-retour (40 points de base).
    expect((total ~/ count).abs(), lessThan(30));
  });

  test('réservation d’achat, frais et déclenchements', () {
    const config = StockMarketConfig(
      brokerageFeeBps: 20,
      brokerageFixedMinor: 100,
    );
    expect(OrderRules.buyReserve(10, 1000, config), 10000 + 100 + 20);
    expect(OrderRules.fees(5000, config, includeFixed: false), 10);
    expect(OrderRules.isTriggered(OrderType.stopLoss, 90, 90), isTrue);
    expect(OrderRules.isTriggered(OrderType.stopLoss, 91, 90), isFalse);
    expect(OrderRules.isTriggered(OrderType.takeProfit, 110, 110), isTrue);
    expect(OrderRules.isTriggered(OrderType.takeProfit, 109, 110), isFalse);
  });

  test('moyennes mobiles et calculs sans dépassement', () {
    expect(simpleMovingAverage([10, 20, 30, 40], 2), [null, 15, 25, 35]);
    expect(mulDiv(9000000000000, 10000, 10000), 9000000000000);
  });
}
