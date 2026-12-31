// ignore_for_file: avoid_print
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/investissement/bourse/catalog/stock_definition.dart';
import 'package:solaris/features/investissement/bourse/contracts/stocks_api.dart';
import 'package:solaris/features/investissement/bourse/contracts/trading_api.dart';
import 'package:solaris/features/investissement/bourse/data/stocks_dao.dart';
import 'package:solaris/features/investissement/bourse/data/market_session.dart';
import 'package:solaris/features/investissement/bourse/data/trading_dao.dart';
import 'package:solaris/features/investissement/bourse/rules/execution/fill_calculator.dart';
import 'package:solaris/features/investissement/bourse/rules/orders/order_rules.dart';
import 'package:solaris/features/investissement/bourse/rules/pricing/stock_market_config.dart';
import 'package:sqflite/sqflite.dart';

import 'support/market_fixture.dart';

void main() {
  late List<StockDefinition> catalog;
  late StockMarketConfig config;
  final start = DateTime.utc(2026, 12, 20, 8);
  const cash = 2000000000;

  setUpAll(() {
    catalog = realCatalog();
    config = realConfig();
  });

  late Database db;
  late TradingDao trading;
  late StocksDao dao;

  Future<void> open({
    int stocksCash = cash,
    String? path,
    String cardId = 'black',
  }) async {
    db = await openMarket(
      catalog: catalog,
      config: config,
      currentTick: 100,
      lastTickAt: start,
      stocksCashMinor: stocksCash,
      cardId: cardId,
      path: path ?? inMemoryDatabasePath,
    );
    trading = TradingDao(
      catalog: catalog,
      config: config,
      databaseProvider: () async => db,
    );
    dao = StocksDao(databaseProvider: () async => db);
  }

  DateTime after(int ticks) =>
      start.add(Duration(seconds: ticks * config.tickSeconds));

  Future<int> balance() async =>
      (await db.query(
            'bank_accounts',
            where: 'id = ?',
            whereArgs: ['acc_stocks'],
          )).single['balance_minor']!
          as int;

  Future<int> price(String ticker) => dao.getPriceMinor(ticker);

  Future<int> held(String ticker) async =>
      ((await dao.getPositionRow(ticker))?['quantity'] as int?) ?? 0;

  OrderRequest request(
    OrderType type, {
    OrderSide side = OrderSide.sell,
    int quantity = 10,
    int? limit,
    int? stop,
    TimeInForce tif = TimeInForce.gtc,
  }) => OrderRequest(
    ticker: 'COLV',
    side: side,
    type: type,
    quantity: quantity,
    limitMinor: limit,
    stopMinor: stop,
    tif: tif,
  );

  test('achat limite : cash bloqué puis libéré à l’annulation', () async {
    await open();
    final limit = await price('COLV') ~/ 2;
    final order = request(OrderType.limit, side: OrderSide.buy, limit: limit);
    expect(await trading.placeOrder(order), OrderResult.placed);
    final reserved = OrderRules.buyReserve(10, limit, config);
    expect(await balance(), cash - reserved);
    final id = (await trading.getOrders()).first.id;
    expect(await trading.cancelOrder(id), isTrue);
    expect(await balance(), cash);
    expect(await trading.cancelOrder(id), isFalse);
    await db.close();
  });

  test('impossible de dépenser deux fois le même solde', () async {
    await open(stocksCash: 4000000);
    final limit = await price('COLV');
    final order = request(
      OrderType.limit,
      side: OrderSide.buy,
      limit: limit ~/ 2,
      quantity: 20,
    );
    expect(await trading.placeOrder(order), OrderResult.placed);
    expect(await trading.placeOrder(order), OrderResult.insufficientFunds);
    expect(await balance(), greaterThanOrEqualTo(0));
    final statuses = (await trading.getOrders()).map((o) => o.status);
    expect(statuses, contains(OrderStatus.rejected));
    await db.close();
  });

  test('impossible de vendre deux fois les mêmes parts', () async {
    await open();
    expect(await held('COLV'), 10);
    final now = await price('COLV');
    expect(
      await trading.placeOrder(request(OrderType.stopLoss, stop: now ~/ 2)),
      OrderResult.placed,
    );
    expect(
      await trading.placeOrder(
        request(OrderType.takeProfit, stop: now * 2, quantity: 1),
      ),
      OrderResult.insufficientShares,
    );
    expect(
      await dao.sell(catalog.first, 1, const FillCalculator()),
      OrderResult.insufficientShares,
    );
    expect(
      await dao.sellAll(catalog.first, const FillCalculator()),
      OrderResult.insufficientShares,
    );
    expect(await held('COLV'), 10);
    await db.close();
  });

  test(
    'un titre scellé refuse les ventes et annule les ordres ouverts',
    () async {
      await open();
      final atMs = start.millisecondsSinceEpoch;
      await db.insert('holding_sealed_positions', {
        'ticker': 'COLV',
        'sealed_at_ms': atMs,
      });
      await db.insert('stock_orders', {
        'ticker': 'COLV',
        'side': 'sell',
        'order_type': 'stop_loss',
        'tif': 'GTC',
        'status': 'pending',
        'qty_total': 1,
        'qty_filled': 0,
        'limit_price_minor': null,
        'stop_price_minor': 1,
        'reserved_cash_minor': 0,
        'reserved_shares': 1,
        'filled_gross_minor': 0,
        'filled_fees_minor': 0,
        'created_tick': 100,
        'expires_tick': null,
        'updated_at_ms': atMs,
        'fail_reason': null,
      });

      await db.transaction((txn) async {
        final session = await MarketSession.load(
          txn,
          catalog: catalog,
          config: config,
        );
        final order = session.orders.single;

        expect(
          session.sell('COLV', 1, atMs, order: order),
          OrderResult.insufficientShares,
        );
        session.match(order, atMs);

        expect(order.status, OrderStatus.cancelled);
        expect(order.reservedShares, 0);
        expect(order.failReason, 'sealed_by_holding');
      });
      await db.close();
    },
  );

  test('la vente avertit et journalise le bénéfice perdu au plafond', () async {
    await open(stocksCash: 9999999, cardId: 'base');
    await db.update(
      'stock_positions',
      {'average_cost_minor': 1},
      where: 'ticker = ?',
      whereArgs: ['COLV'],
    );
    final sale = request(OrderType.market, quantity: 1);
    final preview = await trading.preview(sale);
    expect(preview.cappedProfitLossMinor, greaterThan(0));
    final before = await balance();

    expect(await trading.placeOrder(sale), OrderResult.filled);

    final ledger = (await db.query(
      'stock_ledger',
      where: "ticker = ? AND side = 'sell'",
      whereArgs: ['COLV'],
    )).single;
    expect(ledger['capped_minor'], preview.cappedProfitLossMinor);
    expect(ledger['credited_minor'], (await balance()) - before);
    expect(await balance(), 10000001);
    await db.close();
  });

  test('prix de protection incohérent ou achat stop : refusé', () async {
    await open();
    final now = await price('COLV');
    expect(
      await trading.placeOrder(request(OrderType.stopLoss, stop: now + 1)),
      OrderResult.invalidPrice,
    );
    expect(
      await trading.placeOrder(
        request(OrderType.stopLoss, side: OrderSide.buy, stop: now - 1),
      ),
      OrderResult.invalidPrice,
    );
    await db.close();
  });

  test('take-profit et stop-loss exécutés pendant le rattrapage', () async {
    await open();
    final now = await price('COLV');
    await trading.placeOrder(
      request(OrderType.takeProfit, stop: now + 1, quantity: 4),
    );
    await trading.placeOrder(
      request(OrderType.stopLoss, stop: now - 1, quantity: 6),
    );
    await dao.catchUp(catalog, config, after(360));
    final orders = await trading.getOrders();
    final filled = orders.where((o) => o.status == OrderStatus.filled);
    expect(filled, isNotEmpty);
    for (final order in filled) {
      expect(order.filled, order.quantity);
      expect(order.reservedShares, 0);
    }
    final sold = filled.fold(0, (sum, o) => sum + o.filled);
    expect(await held('COLV'), 10 - sold);
    await db.close();
  });

  test('achat limite au-delà du carnet : exécution partielle', () async {
    await open();
    final limit = (await price('COLV')) * 101 ~/ 100;
    final book = await trading.getOrderBook('COLV');
    final depth = book.sharesWithin(buy: true, limitMinor: limit);
    expect(depth, greaterThan(0));
    final quantity = depth + 50;
    expect(
      await trading.placeOrder(
        request(
          OrderType.limit,
          side: OrderSide.buy,
          limit: limit,
          quantity: quantity,
        ),
      ),
      OrderResult.placed,
    );
    var order = (await trading.getOrders()).first;
    expect(order.status, OrderStatus.partial);
    expect(order.filled, depth);
    expect(order.averagePriceMinor, lessThanOrEqualTo(limit));
    expect(order.reservedCashMinor, greaterThan(0));

    await dao.catchUp(catalog, config, after(30));
    order = (await trading.getOrders()).firstWhere((o) => o.id == order.id);
    expect(order.filled, greaterThanOrEqualTo(depth));
    if (order.status.isOpen) await trading.cancelOrder(order.id);
    final spent = (await db.query('stock_ledger')).fold<int>(
      0,
      (sum, r) =>
          sum +
          (r['quantity']! as int) * (r['price_minor']! as int) +
          (r['fees_minor']! as int),
    );
    // Aucun centime perdu ni créé entre réservation et remplissages.
    expect(await balance(), cash - spent);
    await db.close();
  });

  test('découper un achat ne gonfle ni le cours ni le gain', () async {
    Future<int> shock() async =>
        (await db.query(
              'market_state',
              where: "ticker = 'COLV'",
            )).single['shock_bps']!
            as int;

    await open();
    for (var i = 0; i < 40; i++) {
      await dao.buy(catalog.first, 100, const FillCalculator());
    }
    final split = await shock();
    await db.close();
    await open();
    await dao.buy(catalog.first, 4000, const FillCalculator());
    expect(split, await shock());

    // Revendre aussitôt, en petits lots, reste perdant.
    for (var i = 0; i < 40; i++) {
      await dao.sell(catalog.first, 100, const FillCalculator());
    }
    expect(await balance(), lessThan(cash));
    await db.close();
  });

  test('un ordre JOUR expire et libère sa réservation', () async {
    await open();
    await trading.placeOrder(
      request(
        OrderType.limit,
        side: OrderSide.buy,
        limit: 1,
        tif: TimeInForce.day,
      ),
    );
    expect(await balance(), lessThan(cash));
    for (var run = 1; run <= 5; run++) {
      await dao.catchUp(catalog, config, after(360 * run));
    }
    final order = (await trading.getOrders()).single;
    expect(order.status, OrderStatus.expired);
    expect(order.reservedCashMinor, 0);
    final dividends = (await db.query(
      'stock_dividend_ledger',
    )).fold<int>(0, (sum, r) => sum + (r['amount_minor']! as int));
    expect(await balance(), cash + dividends);
    await db.close();
  });

  test('le journal des annonces est append-only', () async {
    await open();
    await dao.catchUp(catalog, config, after(360));
    expect(await db.query('stock_events_ledger'), isNotEmpty);
    await expectLater(db.delete('stock_events_ledger'), throwsA(anything));
    await expectLater(
      db.update('stock_events_ledger', {'title': 'x'}),
      throwsA(anything),
    );
    expect(await trading.getNews(limit: 5), hasLength(5));
    final facts = await trading.getFundamentals('COLV');
    expect(facts.high52Minor, greaterThanOrEqualTo(facts.low52Minor));
    expect(facts.priceEarningsX10, isNotNull);
    await db.close();
  });

  test('parité : un rattrapage ou plusieurs petits', () async {
    Future<Map<String, List<Map<String, Object?>>>> run(List<int> steps) async {
      await open();
      final now = await price('COLV');
      await trading.placeOrder(
        request(OrderType.stopLoss, stop: now * 99 ~/ 100),
      );
      await trading.placeOrder(
        request(
          OrderType.limit,
          side: OrderSide.buy,
          limit: now,
          quantity: 5000,
        ),
      );
      // Les horodatages de placement dépendent de l’heure réelle.
      await db.update('stock_orders', {'updated_at_ms': 0});
      await db.update('stock_ledger', {'created_at': 0});
      var total = 0;
      for (final step in steps) {
        total += step;
        await dao.catchUp(catalog, config, after(total));
      }
      final snapshot = await marketSnapshot(db);
      snapshot['orders'] = [
        for (final row in snapshot['orders']!)
          {...row}..remove('updated_at_ms'),
      ];
      await db.close();
      return snapshot;
    }

    final once = await run([360]);
    final many = await run([1, 59, 100, 23, 177]);
    for (final table in once.keys) {
      expect(many[table], once[table], reason: table);
    }
  });

  test('chronométrage : 360 ticks × 100 actions', () async {
    final directory = await Directory.systemTemp.createTemp('bourse_v2');
    addTearDown(() => directory.delete(recursive: true));
    await open(path: '${directory.path}/market.db');
    final watch = Stopwatch()..start();
    expect(await dao.catchUp(catalog, config, after(360)), 360);
    watch.stop();
    print('RATTRAPAGE 360×100 : ${watch.elapsedMilliseconds} ms');
    await db.close();
  });
}
