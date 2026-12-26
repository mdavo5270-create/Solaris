// ignore_for_file: avoid_print
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/investissement/bourse/catalog/stock_definition.dart';
import 'package:solaris/features/investissement/bourse/data/stocks_dao.dart';
import 'package:solaris/features/investissement/bourse/rules/pricing/stock_market_config.dart';
import 'package:sqflite/sqflite.dart';

import 'support/market_fixture.dart';
import 'support/reference_catch_up.dart';

void main() {
  late List<StockDefinition> catalog;
  late StockMarketConfig config;
  final start = DateTime.utc(2026, 12, 20, 8);

  setUpAll(() {
    catalog = realCatalog();
    config = realConfig();
  });

  /// Rejoue les mêmes rattrapages sur deux bases et compare après chacun.
  Future<({int payments, int pending, int deferred})> mirror(
    StockMarketConfig config, {
    required int startTick,
    required List<int> runs,
    int stocksCashMinor = 0,
    String cardId = 'base',
  }) async {
    Future<Database> open() => openMarket(
      catalog: catalog,
      config: config,
      currentTick: startTick,
      lastTickAt: start,
      stocksCashMinor: stocksCashMinor,
      cardId: cardId,
    );
    final expected = await open();
    final actual = await open();
    expect(await marketSnapshot(actual), await marketSnapshot(expected));

    var now = start;
    var pending = 0;
    var deferred = 0;
    for (final ticks in runs) {
      now = now.add(Duration(seconds: ticks * config.tickSeconds));
      final reference = await ReferenceCatchUp(
        expected,
      ).catchUp(catalog, config, now);
      final optimised = await StocksDao(
        databaseProvider: () async => actual,
      ).catchUp(catalog, config, now);
      expect(optimised, reference);
      expect(optimised, ticks);

      final before = await marketSnapshot(expected);
      final after = await marketSnapshot(actual);
      for (final table in before.keys) {
        expect(
          after[table],
          before[table],
          reason: '$table après $ticks ticks',
        );
      }
      final open = before['entitlements']!.length;
      if (open > pending) deferred++;
      pending = open;
    }
    final payments = (await actual.query('stock_dividend_ledger')).length;
    await expected.close();
    await actual.close();
    return (payments: payments, pending: pending, deferred: deferred);
  }

  test('60 actions, droits et paiements sur plus de 1 000 ticks', () async {
    expect(catalog, hasLength(60));
    // 100 → 1259 : s'arrête sur un tick de droit (1259), payé au tick 1260.
    final result = await mirror(
      config,
      startTick: 100,
      runs: const [360, 360, 360, 79, 1],
      cardId: 'black', // sans plafond : tous les versements passent
    );
    expect(result.payments, greaterThan(100));
    expect(result.deferred, greaterThan(0));
    expect(result.pending, 0);
  });

  test('plafond de carte atteint en cours de rattrapage', () async {
    await mirror(
      config,
      startTick: 178,
      runs: const [360, 2],
      stocksCashMinor: 9990000,
    );
  });

  test('petite rétention : mêmes bougies conservées', () async {
    await mirror(
      const StockMarketConfig(
        initialHistoryDays: 2,
        retention5m: 3,
        retention1h: 3,
        retention1d: 2,
      ),
      startTick: 1700,
      runs: const [360, 360],
    );
  });

  test('chronométrage et écritures pour 360 ticks', () async {
    final directory = await Directory.systemTemp.createTemp('solaris_bench');
    addTearDown(() => directory.delete(recursive: true));
    final now = start.add(Duration(seconds: 360 * config.tickSeconds));

    Future<({int ms, int rows})> measure(
      String name,
      Future<int> Function(Database db) run,
    ) async {
      final db = await openMarket(
        catalog: catalog,
        config: config,
        currentTick: 100,
        lastTickAt: start,
        path: '${directory.path}/$name.db',
      );
      Future<int> changes() async =>
          (await db.rawQuery('SELECT total_changes() AS n')).single['n']!
              as int;
      final before = await changes();
      final watch = Stopwatch()..start();
      expect(await run(db), 360);
      watch.stop();
      final rows = await changes() - before;
      await db.close();
      return (ms: watch.elapsedMilliseconds, rows: rows);
    }

    final before = await measure(
      'avant',
      (db) => ReferenceCatchUp(db).catchUp(catalog, config, now),
    );
    final after = await measure(
      'apres',
      (db) => StocksDao(
        databaseProvider: () async => db,
      ).catchUp(catalog, config, now),
    );
    print('AVANT : ${before.ms} ms, ${before.rows} lignes écrites');
    print('APRÈS : ${after.ms} ms, ${after.rows} lignes écrites');
    expect(after.rows, lessThan(before.rows ~/ 10));
  });
}
