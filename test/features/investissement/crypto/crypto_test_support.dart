import 'dart:io';

import 'package:solaris/core/database/database_constants.dart';
import 'package:solaris/core/database/migrations/database_migration_v1.dart';
import 'package:solaris/core/database/migrations/database_migration_v2.dart';
import 'package:solaris/core/database/migrations/database_migration_v3.dart';
import 'package:solaris/core/database/migrations/database_migration_v8.dart';
import 'package:solaris/core/database/migrations/database_migration_v17.dart';
import 'package:solaris/core/database/seeds/initial_data.dart';
import 'package:solaris/features/investissement/crypto/application/crypto_service.dart';
import 'package:solaris/features/investissement/crypto/catalog/crypto_catalog_loader.dart';
import 'package:solaris/features/investissement/crypto/data/crypto_dao.dart';
import 'package:solaris/features/investissement/crypto/data/crypto_repository_impl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class TestClock {
  DateTime now = DateTime.utc(2026, 12, 23, 10, 17);
  void advance(Duration d) => now = now.add(d);
}

class Harness {
  Harness(this.db, this.clock, this.service);

  final Database db;
  final TestClock clock;
  final CryptoService service;

  CryptoDao get dao => CryptoDao(db);
}

Future<Harness> openHarness({
  int seed = 7,
  String path = inMemoryDatabasePath,
  DatabaseFactory? factory,
  int checking = 100000000,
  int historyDays = 3,
}) async {
  sqfliteFfiInit();
  final db = await (factory ?? databaseFactoryFfi).openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: DatabaseConstants.dbVersion,
      singleInstance: false,
      onCreate: (db, _) async {
        await _runMigration(db, DatabaseMigrationV1.statements);
        await db.insert('bank_accounts', {
          'id': DatabaseConstants.accountChecking,
          'balance_minor': checking,
        });
        await db.insert('bank_accounts', {
          'id': DatabaseConstants.accountStocks,
          'balance_minor': 0,
        });
        await _runMigration(db, DatabaseMigrationV2.statements);
        await _runMigration(db, DatabaseMigrationV3.statements);
        await _runMigration(db, DatabaseMigrationV8.statements);
        await _runMigration(db, DatabaseMigrationV17.statements);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 1) {
          await _runMigration(db, DatabaseMigrationV1.statements);
        }
        if (oldVersion < 2) {
          await _runMigration(db, DatabaseMigrationV2.statements);
        }
        if (oldVersion < 3) {
          await _runMigration(db, DatabaseMigrationV3.statements);
        }
        if (oldVersion < 8) {
          await _runMigration(db, DatabaseMigrationV8.statements);
          await _runMigration(db, DatabaseMigrationV17.statements);
        }
      },
    ),
  );
  await db.insert('bank_accounts', {
    'id': DatabaseConstants.accountChecking,
    'balance_minor': checking,
  }, conflictAlgorithm: ConflictAlgorithm.ignore);
  await db.insert('bank_accounts', {
    'id': DatabaseConstants.accountStocks,
    'balance_minor': 0,
  }, conflictAlgorithm: ConflictAlgorithm.ignore);
  await InitialData.seedIfNeeded(db);
  final clock = TestClock();
  final service = CryptoService(
    catalog: const CryptoCatalogLoader().parse(
      File('assets/catalogs/cryptos.json').readAsStringSync(),
    ),
    repository: CryptoRepositoryImpl(database: () async => db),
    clock: () => clock.now,
    seed: seed,
    historyDays: historyDays,
  );
  return Harness(db, clock, service);
}

Future<void> _runMigration(DatabaseExecutor db, List<String> statements) async {
  for (final statement in statements) {
    await db.execute(statement);
  }
}
