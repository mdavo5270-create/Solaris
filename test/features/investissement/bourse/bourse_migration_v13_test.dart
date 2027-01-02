import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/database/database_constants.dart';
import 'package:solaris/core/database/migrations/database_migration_v1.dart';
import 'package:solaris/core/database/migrations/database_migration_v12.dart';
import 'package:solaris/core/database/migrations/database_migration_v13.dart';
import 'package:solaris/core/database/migrations/database_migration_v2.dart';
import 'package:solaris/core/database/migrations/database_migration_v3.dart';
import 'package:solaris/core/database/migrations/database_migration_v4.dart';
import 'package:solaris/core/database/migrations/database_migration_v5.dart';
import 'package:solaris/core/database/migrations/database_migration_v6.dart';
import 'package:solaris/core/database/migrations/database_migration_v7.dart';
import 'package:solaris/core/database/migrations/database_migration_v8.dart';
import 'package:solaris/core/database/migrations/database_migration_v9.dart';
import 'package:solaris/core/database/migrations/database_migration_v10.dart';
import 'package:solaris/core/database/migrations/database_migration_v11.dart';
import 'package:solaris/core/database/migrations/database_migration_v14.dart';
import 'package:solaris/core/database/migrations/database_migration_v15.dart';
import 'package:solaris/features/investissement/bourse/data/stocks_dao.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;

import 'package:solaris/core/database/seeds/initial_data.dart';

import 'support/market_fixture.dart';

void main() {
  test('v12 Construction → v13 Bourse : rien n’est perdu', () async {
    ffi.sqfliteFfiInit();
    final db = await ffi.databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    addTearDown(db.close);
    for (final statement in [
      ...DatabaseMigrationV1.statements,
      ...DatabaseMigrationV2.statements,
      ...DatabaseMigrationV3.statements,
      ...DatabaseMigrationV4.statements,
    ]) {
      await db.execute(statement);
    }
    await InitialData.seedIfNeeded(db);
    final catalog = realCatalog();
    // Une partie commencée avec les 60 premières actions.
    for (final stock in catalog.take(60)) {
      await db.insert('market_state', {
        'ticker': stock.ticker,
        'price_minor': stock.initialPriceMinor + 123,
        'tick': 500,
        'seed': worldSeed,
        'updated_at': 1,
        'float_shares': stock.floatShares,
        'available_shares': stock.floatShares - 2,
      });
      await db.insert('stock_candles', {
        'ticker': stock.ticker,
        'timeframe': '5m',
        'bucket_start_tick': 493,
        'open_minor': 1,
        'high_minor': 3,
        'low_minor': 1,
        'close_minor': 2,
        'volume': 4,
      });
    }
    await db.update('game_profile', {'current_tick': 500}, where: 'id = 1');
    await db.insert('stock_positions', {
      'ticker': 'COLV',
      'quantity': 2,
      'average_cost_minor': 100,
    });
    await db.update('bank_accounts', {
      'balance_minor': 4321,
    }, where: "id = 'acc_stocks'");
    final accounts = await db.query('bank_accounts', orderBy: 'id');
    final candles = await db.query('stock_candles', orderBy: 'ticker');

    for (final statement in DatabaseMigrationV12.statements) {
      await db.execute(statement);
    }
    for (final statement in DatabaseMigrationV13.statements) {
      await db.execute(statement);
    }
    await StocksDao(
      databaseProvider: () async => db,
    ).initializeMarket(catalog, realConfig());

    expect(DatabaseConstants.dbVersion, 16);
    expect(await db.query('bank_accounts', orderBy: 'id'), accounts);
    final states = await db.query('market_state');
    expect(states, hasLength(100));
    final old = states.singleWhere((s) => s['ticker'] == 'COLV');
    expect(old['price_minor'], catalog.first.initialPriceMinor + 123);
    expect(old['available_shares'], catalog.first.floatShares - 2);
    final tickers = catalog.take(60).map((s) => s.ticker).toSet();
    final kept = await db.query('stock_candles', orderBy: 'ticker');
    expect(kept.where((c) => tickers.contains(c['ticker'])).toList(), candles);
    final added = kept.where((c) => c['ticker'] == 'APXO').toList();
    expect(added, hasLength(realConfig().retention5m));
    expect((await db.query('stock_positions')).single['quantity'], 2);
  });

  test('migration v1 vers v15 conserve les soldes existants', () async {
    ffi.sqfliteFfiInit();
    final db = await ffi.databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    addTearDown(db.close);
    for (final migration in [
      DatabaseMigrationV1.statements,
      DatabaseMigrationV2.statements,
      DatabaseMigrationV3.statements,
      DatabaseMigrationV4.statements,
      DatabaseMigrationV5.statements,
      DatabaseMigrationV6.statements,
      DatabaseMigrationV7.statements,
      DatabaseMigrationV8.statements,
      DatabaseMigrationV9.statements,
      DatabaseMigrationV10.statements,
      DatabaseMigrationV11.statements,
      DatabaseMigrationV12.statements,
      DatabaseMigrationV13.statements,
      DatabaseMigrationV14.statements,
      DatabaseMigrationV15.statements,
    ]) {
      for (final statement in migration) {
        await db.execute(statement);
      }
    }
    await InitialData.seedIfNeeded(db);
    await db.update(
      'bank_accounts',
      {'balance_minor': 123456789},
      where: 'id = ?',
      whereArgs: [DatabaseConstants.accountStocks],
    );
    final balance = await db.query(
      'bank_accounts',
      where: 'id = ?',
      whereArgs: [DatabaseConstants.accountStocks],
    );

    expect(balance.single['balance_minor'], 123456789);
  });

  test('migration v13 vers v15 conserve portefeuille et ordres', () async {
    ffi.sqfliteFfiInit();
    final db = await ffi.databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    addTearDown(db.close);
    for (final migration in [
      DatabaseMigrationV1.statements,
      DatabaseMigrationV2.statements,
      DatabaseMigrationV3.statements,
      DatabaseMigrationV4.statements,
      DatabaseMigrationV12.statements,
      DatabaseMigrationV13.statements,
      DatabaseMigrationV14.statements,
      DatabaseMigrationV15.statements,
    ]) {
      for (final statement in migration) {
        await db.execute(statement);
      }
    }
    await InitialData.seedIfNeeded(db);
    await db.insert('stock_positions', {
      'ticker': 'COLV',
      'quantity': 7,
      'average_cost_minor': 123,
    });

    expect((await db.query('stock_positions')).single['quantity'], 7);
  });
}
