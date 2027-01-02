import 'dart:convert';
import 'dart:io';

import 'package:solaris/core/database/database_constants.dart';
import 'package:solaris/core/database/migrations/database_migration_v1.dart';
import 'package:solaris/core/database/migrations/database_migration_v12.dart';
import 'package:solaris/core/database/migrations/database_migration_v2.dart';
import 'package:solaris/core/database/migrations/database_migration_v3.dart';
import 'package:solaris/core/database/migrations/database_migration_v4.dart';
import 'package:solaris/core/database/migrations/database_migration_v13.dart';
import 'package:solaris/core/database/migrations/database_migration_v14.dart';
import 'package:solaris/core/database/migrations/database_migration_v15.dart';
import 'package:solaris/core/database/migrations/database_migration_v16.dart';
import 'package:solaris/core/database/migrations/database_migration_v17.dart';
import 'package:solaris/core/database/seeds/initial_data.dart';
import 'package:solaris/features/investissement/bourse/catalog/stock_definition.dart';
import 'package:solaris/features/investissement/bourse/data/stocks_dao.dart';
import 'package:solaris/features/investissement/bourse/rules/pricing/stock_market_config.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;

List<StockDefinition> realCatalog() {
  final json =
      jsonDecode(File('assets/catalogs/stocks.json').readAsStringSync())
          as Map<String, dynamic>;
  return [
    for (final entry in json['stocks'] as List<dynamic>)
      StockDefinition.fromJson(entry as Map<String, dynamic>),
  ];
}

StockMarketConfig realConfig() => StockMarketConfig.fromJson(
  jsonDecode(File('assets/config/stock_market.json').readAsStringSync())
      as Map<String, dynamic>,
);

const worldSeed = 20261225;

/// Base prête au rattrapage : marché initialisé, positions sur une action sur
/// deux, graine et horloge fixées.
Future<Database> openMarket({
  required List<StockDefinition> catalog,
  required StockMarketConfig config,
  required int currentTick,
  required DateTime lastTickAt,
  String path = inMemoryDatabasePath,
  int stocksCashMinor = 0,
  String cardId = 'base',
}) async {
  ffi.sqfliteFfiInit();
  final db = await ffi.databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(singleInstance: false),
  );
  for (final statement in [
    ...DatabaseMigrationV1.statements,
    ...DatabaseMigrationV2.statements,
    ...DatabaseMigrationV3.statements,
    ...DatabaseMigrationV4.statements,
    ...DatabaseMigrationV12.statements,
    ...DatabaseMigrationV13.statements,
    ...DatabaseMigrationV14.statements,
    ...DatabaseMigrationV15.statements,
    DatabaseMigrationV16.statements[0],
    DatabaseMigrationV16.statements[1],
    DatabaseMigrationV16.statements[5],
    ...DatabaseMigrationV17.statements,
  ]) {
    await db.execute(statement);
  }
  await InitialData.seedIfNeeded(db);
  await db.update('game_profile', {
    'world_seed': worldSeed,
    'active_card_id': cardId,
    'current_tick': currentTick,
    'last_tick_at': lastTickAt.millisecondsSinceEpoch,
  }, where: 'id = 1');
  for (var index = 0; index < catalog.length; index += 2) {
    await db.insert('stock_positions', {
      'ticker': catalog[index].ticker,
      'quantity': 10 + index * 7,
      'average_cost_minor': catalog[index].initialPriceMinor,
    });
  }
  await StocksDao(
    databaseProvider: () async => db,
  ).initializeMarket(catalog, config);
  // initializeMarket horodate avec l'heure réelle : on la neutralise.
  await db.update('market_state', {
    'updated_at': lastTickAt.millisecondsSinceEpoch,
  });
  await db.update(
    'bank_accounts',
    {'balance_minor': stocksCashMinor},
    where: 'id = ?',
    whereArgs: [DatabaseConstants.accountStocks],
  );
  return db;
}

/// Tout ce que le rattrapage a le droit de modifier.
Future<Map<String, List<Map<String, Object?>>>> marketSnapshot(
  Database db,
) async => {
  'market_state': await db.query('market_state', orderBy: 'ticker'),
  'orders': await db.query('stock_orders', orderBy: 'id'),
  'trades': await db.query(
    'stock_ledger',
    columns: const ['ticker', 'quantity', 'price_minor', 'fees_minor', 'side'],
    orderBy: 'id',
  ),
  'events': await db.query('stock_events_ledger', orderBy: 'id'),
  'macro': await db.query('stock_macro_state'),
  'positions': await db.query('stock_positions', orderBy: 'ticker'),
  'ledger': await db.query(
    'stock_dividend_ledger',
    columns: const ['ticker', 'amount_minor', 'tick', 'created_at'],
    orderBy: 'id',
  ),
  'entitlements': await db.query(
    'stock_dividend_entitlements',
    orderBy: 'ticker, pay_tick',
  ),
  'stocks_balance': await db.query(
    'bank_accounts',
    columns: const ['balance_minor'],
    where: 'id = ?',
    whereArgs: [DatabaseConstants.accountStocks],
  ),
  'candles': await db.query(
    'stock_candles',
    orderBy: 'ticker, timeframe, bucket_start_tick',
  ),
  'profile': await db.query(
    'game_profile',
    columns: const ['current_tick', 'last_tick_at'],
  ),
};
