import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;
import 'package:solaris/core/database/database_constants.dart';
import 'package:solaris/core/database/migrations/database_migration_v1.dart';
import 'package:solaris/core/database/migrations/database_migration_v2.dart';
import 'package:solaris/core/database/migrations/database_migration_v3.dart';
import 'package:solaris/core/database/migrations/database_migration_v4.dart';
import 'package:solaris/core/database/seeds/initial_data.dart';

void main() {
  setUpAll(() {
    ffi.sqfliteFfiInit();
    databaseFactory = ffi.databaseFactoryFfi;
  });

  test(
    'v1 to v4 preserves banking and stock data and creates stock favorites',
    () async {
      final db = await openDatabase(
        inMemoryDatabasePath,
        version: 4,
        singleInstance: false,
        onCreate: (db, _) async {
          await _run(db, DatabaseMigrationV1.statements);
          await db.insert('bank_accounts', {
            'id': DatabaseConstants.accountChecking,
            'balance_minor': 250000,
          });
          await db.insert('bank_accounts', {
            'id': DatabaseConstants.accountStocks,
            'balance_minor': 87500,
          });
          await db.insert('stock_positions', {
            'ticker': 'BERM',
            'quantity': 7,
            'average_cost_minor': 12000,
          });
          await db.insert('market_state', {
            'ticker': 'BERM',
            'price_minor': 15000,
            'tick': 42,
            'seed': 123,
            'updated_at': 456,
          });
          await db.insert('candles', {
            'ticker': 'BERM',
            'tick': 42,
            'open_minor': 14000,
            'high_minor': 16000,
            'low_minor': 13000,
            'close_minor': 15000,
            'volume': 99,
          });
          await _run(db, DatabaseMigrationV2.statements);
          await _run(db, DatabaseMigrationV3.statements);
          await _run(db, DatabaseMigrationV4.statements);
        },
      );
      addTearDown(db.close);

      await db.insert('crypto_market_state', {
        'symbol': 'BTC',
        'seed': 1,
        'hour': 2,
        'hour_open_minor': 30000,
        'step': 5,
        'price_minor': 32000,
        'available_units': 10,
      });
      await db.insert('crypto_candles', {
        'symbol': 'BTC',
        'resolution': 'h',
        'bucket': 2,
        'open_minor': 30000,
        'high_minor': 33000,
        'low_minor': 29000,
        'close_minor': 32000,
        'volume': 10,
      });
      await db.insert('crypto_positions', {
        'symbol': 'BTC',
        'units': 3,
        'cost_minor': 90000,
      });

      await _run(db, DatabaseMigrationV3.statements);
      await InitialData.seedIfNeeded(db);
      await db.insert('stock_favorites', {'ticker': 'BERM', 'created_at': 789});
      await _run(db, DatabaseMigrationV4.statements);

      expect(
        await db.query(
          'bank_accounts',
          columns: const ['balance_minor'],
          where: 'id = ?',
          whereArgs: [DatabaseConstants.accountChecking],
        ),
        [
          {'balance_minor': 250000},
        ],
      );
      expect(
        await db.query(
          'bank_accounts',
          columns: const ['balance_minor'],
          where: 'id = ?',
          whereArgs: [DatabaseConstants.accountStocks],
        ),
        [
          {'balance_minor': 87500},
        ],
      );
      expect(
        await db.query(
          'stock_positions',
          where: 'ticker = ?',
          whereArgs: ['BERM'],
        ),
        hasLength(1),
      );
      expect(
        await db.query(
          'stock_favorites',
          where: 'ticker = ?',
          whereArgs: ['BERM'],
        ),
        hasLength(1),
      );
      expect(
        await db.query(
          'market_state',
          where: 'ticker = ?',
          whereArgs: ['BERM'],
        ),
        hasLength(1),
      );
      expect(
        await db.query('candles', where: 'ticker = ?', whereArgs: ['BERM']),
        hasLength(1),
      );
      expect(await db.query('crypto_market_state'), isEmpty);
      expect(await db.query('crypto_candles'), isEmpty);
      expect(
        await db.query(
          'crypto_positions',
          where: 'symbol = ?',
          whereArgs: ['BTC'],
        ),
        hasLength(1),
      );
      expect(
        await db.query(
          'bank_accounts',
          columns: const ['balance_minor', 'display_name'],
          where: 'id = ?',
          whereArgs: [DatabaseConstants.accountCrypto],
        ),
        [
          {'balance_minor': 0, 'display_name': 'Compte Crypto'},
        ],
      );
      expect(
        (await db.query(
          'game_profile',
          columns: const ['unlocked_card_ids'],
        )).single['unlocked_card_ids'],
        'base',
      );
    },
  );
}

Future<void> _run(DatabaseExecutor db, List<String> statements) async {
  for (final statement in statements) {
    await db.execute(statement);
  }
}
