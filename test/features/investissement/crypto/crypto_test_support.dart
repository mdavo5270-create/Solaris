import 'dart:io';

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
  int historyDays = 45,
}) async {
  sqfliteFfiInit();
  final db = await (factory ?? databaseFactoryFfi).openDatabase(
    path,
    options: OpenDatabaseOptions(singleInstance: false),
  );
  await db.execute(
    'CREATE TABLE IF NOT EXISTS bank_accounts '
    '(id TEXT PRIMARY KEY, balance_minor INTEGER NOT NULL)',
  );
  await db.insert('bank_accounts', {
    'id': 'acc_checking',
    'balance_minor': checking,
  }, conflictAlgorithm: ConflictAlgorithm.ignore);
  await db.insert('bank_accounts', {
    'id': 'acc_stocks',
    'balance_minor': 0,
  }, conflictAlgorithm: ConflictAlgorithm.ignore);
  await CryptoSchema.migrate(db);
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
