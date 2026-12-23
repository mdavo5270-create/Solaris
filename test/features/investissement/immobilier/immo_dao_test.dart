import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;
import 'package:solaris/core/database/database_constants.dart';
import 'package:solaris/core/database/migrations/database_migration_v1.dart';
import 'package:solaris/core/database/migrations/database_migration_v2.dart';
import 'package:solaris/core/database/migrations/database_migration_v3.dart';
import 'package:solaris/core/database/migrations/database_migration_v4.dart';
import 'package:solaris/core/database/migrations/database_migration_v5.dart';
import 'package:solaris/core/database/seeds/initial_data.dart';
import 'package:solaris/features/investissement/immobilier/contracts/immo_models.dart';
import 'package:solaris/features/investissement/immobilier/data/immo_dao.dart';
import 'package:solaris/features/investissement/immobilier/rules/rent_rules.dart';
import 'package:solaris/features/investissement/immobilier/rules/upgrade_rules.dart';

import 'immo_test_support.dart';

void main() {
  final catalog = loadCatalog();
  final migrations = <List<String>>[
    DatabaseMigrationV1.statements,
    DatabaseMigrationV2.statements,
    DatabaseMigrationV3.statements,
    DatabaseMigrationV4.statements,
    DatabaseMigrationV5.statements,
  ];
  late Database database;
  late ImmoDao dao;
  late DateTime now;

  setUpAll(() {
    ffi.sqfliteFfiInit();
    databaseFactory = ffi.databaseFactoryFfi;
  });

  Future<void> migrate(
    DatabaseExecutor db,
    int oldVersion,
    int newVersion,
  ) async {
    for (var version = oldVersion + 1; version <= newVersion; version++) {
      for (final statement in migrations[version - 1]) {
        await db.execute(statement);
      }
    }
  }

  Future<Database> open(String path, int version) => openDatabase(
    path,
    version: version,
    singleInstance: false,
    onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
    onCreate: (db, newVersion) => migrate(db, 0, newVersion),
    onUpgrade: migrate,
  );

  ImmoDao daoFor(Database db) =>
      ImmoDao(databaseProvider: () async => db, clock: () => now);

  setUp(() async {
    now = DateTime.utc(2026, 1, 1);
    database = await open(inMemoryDatabasePath, DatabaseConstants.dbVersion);
    await InitialData.seedIfNeeded(database);
    dao = daoFor(database);
    await dao.initialize(catalog);
  });

  tearDown(() => database.close());

  Future<void> fund(int minor) => database.update(
    'bank_accounts',
    {'balance_minor': minor},
    where: 'id = ?',
    whereArgs: [DatabaseConstants.accountImmobilier],
  );

  Future<int> balance() async => (await dao.load()).balanceMinor;

  void advance(int periods) =>
      now = now.add(Duration(milliseconds: rentPeriodMs * periods));

  test(
    'la migration v4 vers v5 conserve les favoris et le compte Crypto',
    () async {
      final directory = await Directory.systemTemp.createTemp('solaris_v5');
      addTearDown(() => directory.delete(recursive: true));
      final path = p.join(directory.path, 'solaris.db');

      var db = await open(path, 4);
      await InitialData.seedIfNeeded(db);
      await db.delete(
        'bank_accounts',
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountImmobilier],
      );
      await db.update(
        'bank_accounts',
        {'balance_minor': 123456},
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountCrypto],
      );
      await db.insert('stock_favorites', {'ticker': 'COLV', 'created_at': 456});
      await db.insert('stock_positions', {
        'ticker': 'COLV',
        'quantity': 3,
        'average_cost_minor': 280000,
      });
      await db.insert('stock_ledger', {
        'ticker': 'COLV',
        'quantity': 3,
        'price_minor': 280000,
        'fees_minor': 1260,
        'side': 'buy',
        'created_at': 1,
      });
      final accountsBefore = await db.query('bank_accounts', orderBy: 'id');
      final favoritesBefore = await db.query('stock_favorites');
      await db.close();

      db = await open(path, 5);
      addTearDown(db.close);
      await InitialData.seedIfNeeded(db);
      final accountsAfter = await db.query('bank_accounts', orderBy: 'id');
      expect(
        accountsAfter.where((row) => row['id'] != 'acc_immo').toList(),
        accountsBefore,
      );
      expect(await db.query('stock_favorites'), favoritesBefore);
      final immo = accountsAfter.singleWhere((row) => row['id'] == 'acc_immo');
      expect(immo['balance_minor'], 0);
      expect(immo['account_number'], matches(RegExp(r'^\d{12}$')));
      final crypto = accountsAfter.singleWhere(
        (row) => row['id'] == DatabaseConstants.accountCrypto,
      );
      expect(crypto['balance_minor'], 123456);
      expect(await db.query('stock_positions'), hasLength(1));
      expect(await db.query('stock_ledger'), hasLength(1));
    },
  );

  test(
    'achat refusé à 0, réussi après dépôt ; retrait sans découvert',
    () async {
      expect(await balance(), 0);
      expect(await dao.buy('p16'), ImmoResult.insufficientFunds);
      expect((await dao.load()).owned, isEmpty);
      expect(await dao.deposit(45000000), ImmoResult.done);
      expect(await dao.buy('p16'), ImmoResult.done);
      expect(await balance(), 0);
      expect(await dao.buy('p16'), ImmoResult.alreadyOwned);
      expect(await dao.withdraw(100), ImmoResult.insufficientFunds);
      expect(await database.query('bank_transfers'), hasLength(1));
    },
  );

  test('loyers : base, Silver puis Silver avec Bailleur', () async {
    await fund(50000000);
    await dao.buy('p16');
    advance(1);
    expect(await balance(), 5000000 + 225000);

    expect(await dao.selectCard('silver'), ImmoResult.done);
    advance(1);
    expect(await balance(), 5000000 + 225000 + 231750);

    await dao.buy('p01');
    advance(1);
    await dao.load();
    final last = (await database.query(
      'rent_ledger',
      where: "property_id = 'p16'",
      orderBy: 'id DESC',
      limit: 1,
    )).single;
    expect(last['amount_minor'], 235125);
  });

  test('le #77 verse 75 000 000 Lira sans dépassement', () async {
    await fund(1500000000000);
    expect(await dao.buy('p77'), ImmoResult.done);
    advance(1);
    expect(await balance(), 7500000000);
  });

  test('rattrapage plafonné et recul d’horloge bloqué', () async {
    await fund(5000000);
    await dao.buy('p01');
    advance(100);
    expect(await balance(), 25000 * maxCatchUpPeriods);

    final latest = now;
    now = now.subtract(const Duration(days: 30));
    expect(await balance(), 25000 * maxCatchUpPeriods);
    now = latest;
    expect(await balance(), 25000 * maxCatchUpPeriods);
    advance(1);
    expect(await balance(), 25000 * (maxCatchUpPeriods + 1));
  });

  test('amélioration : débit exact, valeur à jour, une seule fois', () async {
    await fund(45000000 + 900000);
    await dao.buy('p16');
    expect(await dao.upgrade('p16', 'kitchen'), ImmoResult.insufficientFunds);
    expect(await dao.upgrade('p16', 'paint'), ImmoResult.done);
    final snapshot = await dao.load();
    expect(snapshot.balanceMinor, 0);
    expect(snapshot.owned['p16']!.valueMinor, 46350000);
    expect(snapshot.owned['p16']!.capitalGainMinor, 450000);
    expect(await dao.upgrade('p16', 'paint'), ImmoResult.alreadyDone);
  });

  test('vente : crédit exact et bien retiré', () async {
    await fund(45900000);
    await dao.buy('p16');
    await dao.upgrade('p16', 'paint');
    expect(await dao.sell('p16'), ImmoResult.done);
    final snapshot = await dao.load();
    expect(snapshot.balanceMinor, 40788000);
    expect(snapshot.owned, isEmpty);
    expect(snapshot.badges, contains('first_roof'));
    expect(await dao.sell('p16'), ImmoResult.notOwned);
    expect(await database.query('property_ledger'), hasLength(3));
    final sale = (await database.query(
      'property_ledger',
      where: "kind = 'sell'",
    )).single;
    expect(sale['amount_minor'], 40788000);
  });

  test('badges débloqués, carte et favoris persistés', () async {
    expect(await dao.selectCard('base'), ImmoResult.done);
    expect(await dao.selectCard('silver'), ImmoResult.cardLocked);
    expect(await dao.selectCard('gold'), ImmoResult.cardLocked);
    expect(await dao.selectCard('legend'), ImmoResult.cardLocked);
    await fund(1000000000);
    for (final id in ['p01', 'p02', 'p03', 'p04']) {
      expect(await dao.buy(id), ImmoResult.done);
      for (final type in UpgradeType.values) {
        expect(await dao.upgrade(id, type.id), ImmoResult.done);
      }
    }
    expect((await dao.load()).badges, hasLength(10));
    expect(await dao.selectCard('legend'), ImmoResult.done);
    await dao.toggleFavorite('p16');
    final numbers = (await dao.load()).cardNumbers;

    final reopened = daoFor(database);
    await reopened.initialize(catalog);
    final snapshot = await reopened.load();
    expect(snapshot.selectedCardId, 'legend');
    expect(snapshot.favorites, {'p16'});
    expect(snapshot.cardNumbers, numbers);
  });

  test('les journaux sont en ajout seul', () async {
    await fund(5000000);
    await dao.buy('p01');
    await expectLater(
      database.delete('property_ledger'),
      throwsA(isA<DatabaseException>()),
    );
  });
}
