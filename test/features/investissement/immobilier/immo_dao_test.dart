import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;
import 'package:solaris/core/database/database_constants.dart';
import 'package:solaris/core/database/migrations/database_migration_v1.dart';
import 'package:solaris/core/database/migrations/database_migration_v10.dart';
import 'package:solaris/core/database/migrations/database_migration_v11.dart';
import 'package:solaris/core/database/migrations/database_migration_v12.dart';
import 'package:solaris/core/database/migrations/database_migration_v13.dart';
import 'package:solaris/core/database/migrations/database_migration_v14.dart';
import 'package:solaris/core/database/migrations/database_migration_v15.dart';
import 'package:solaris/core/database/migrations/database_migration_v16.dart';
import 'package:solaris/core/database/migrations/database_migration_v17.dart';
import 'package:solaris/core/database/migrations/database_migration_v2.dart';
import 'package:solaris/core/database/migrations/database_migration_v3.dart';
import 'package:solaris/core/database/migrations/database_migration_v4.dart';
import 'package:solaris/core/database/migrations/database_migration_v5.dart';
import 'package:solaris/core/database/migrations/database_migration_v6.dart';
import 'package:solaris/core/database/migrations/database_migration_v7.dart';
import 'package:solaris/core/database/migrations/database_migration_v8.dart';
import 'package:solaris/core/database/migrations/database_migration_v9.dart';
import 'package:solaris/core/database/seeds/initial_data.dart';
import 'package:solaris/features/investissement/immobilier/contracts/immo_models.dart';
import 'package:solaris/features/investissement/immobilier/data/immo_dao.dart';
import 'package:solaris/features/investissement/immobilier/rules/badge_rules.dart';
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
    DatabaseMigrationV16.statements,
    DatabaseMigrationV17.statements,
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

  test('la migration v5 vers v6 conserve les données immobilières', () async {
    final directory = await Directory.systemTemp.createTemp('solaris_v6');
    addTearDown(() => directory.delete(recursive: true));
    final path = p.join(directory.path, 'solaris.db');

    var db = await open(path, 5);
    await InitialData.seedIfNeeded(db);
    final legacyDao = daoFor(db);
    await legacyDao.initialize(catalog);
    await db.update(
      'bank_accounts',
      {'balance_minor': 7654321},
      where: 'id = ?',
      whereArgs: [DatabaseConstants.accountImmobilier],
    );
    await db.insert('property_favorites', {'property_id': 'p01'});
    await db.close();

    db = await open(path, 6);
    addTearDown(db.close);
    expect(await db.query('immo_equipped_badges'), isEmpty);
    expect(
      (await db.query(
        'bank_accounts',
        columns: const ['balance_minor'],
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountImmobilier],
      )).single['balance_minor'],
      7654321,
    );
    expect(await db.query('property_favorites'), [
      {'property_id': 'p01'},
    ]);
    expect(await db.query('property_catalog'), hasLength(120));
  });

  test('les migrations v6 vers v9 préservent les données persistées', () async {
    final directory = await Directory.systemTemp.createTemp('solaris_v8');
    addTearDown(() => directory.delete(recursive: true));
    final path = p.join(directory.path, 'solaris.db');

    var db = await open(path, 6);
    await InitialData.seedIfNeeded(db);
    await daoFor(db).initialize(catalog);
    await db.insert('immo_equipped_badges', {
      'card_id': 'base',
      'badge_id': 'first_roof',
    });
    await db.insert('immo_equipped_badges', {
      'card_id': 'base',
      'badge_id': 'landlord',
    });
    await db.close();

    db = await open(path, 9);
    addTearDown(db.close);
    final slots = await db.query(
      'immo_equipped_badges',
      where: 'card_id = ?',
      whereArgs: ['base'],
      orderBy: 'slot_index',
    );
    expect(slots.map((row) => row['badge_id']), ['first_roof', 'landlord']);
    expect(slots.map((row) => row['slot_index']), [0, 1]);
    expect(await db.query('crypto_catalog_state'), isEmpty);
  });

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

  test(
    'la synchronisation ajoute p78-p120 sans altérer un bien possédé',
    () async {
      await dao.initialize(
        catalog
            .where((property) => int.parse(property.id.substring(1)) <= 77)
            .toList(),
      );
      await fund(45000000);
      expect(await dao.buy('p16'), ImmoResult.done);
      final before = (await dao.load()).owned['p16']!;

      await dao.initialize(catalog);

      final after = (await dao.load()).owned['p16']!;
      expect(await database.query('property_catalog'), hasLength(120));
      expect(after.purchasePriceMinor, before.purchasePriceMinor);
      expect(after.property.id, before.property.id);
      expect(
        await database.query(
          'owned_properties',
          where: 'property_id = ?',
          whereArgs: ['p16'],
        ),
        hasLength(1),
      );
      final catalogRows = await database.query('property_catalog');
      expect(
        catalogRows.where(
          (row) => int.parse((row['id']! as String).substring(1)) >= 78,
        ),
        hasLength(43),
      );
    },
  );

  test('achat, loyer, amélioration et revente de p120', () async {
    await database.update('immo_profile', {
      'selected_card_id': 'legend',
    }, where: 'id = 1');
    await fund(2250000000000);

    expect(await dao.buy('p120'), ImmoResult.done);
    expect(await balance(), 50000000000);
    expect(await dao.upgrade('p120', 'paint'), ImmoResult.done);
    expect((await dao.load()).owned['p120']!.valueMinor, 2266000000000);
    advance(1);
    expect(await balance(), 20162500000);
    expect(await dao.sell('p120'), ImmoResult.done);
    expect(await balance(), 2014242500000);
    expect((await dao.load()).owned, isEmpty);
    final sale = (await database.query(
      'property_ledger',
      where: "property_id = 'p120' AND kind = 'sell'",
    )).single;
    expect(sale['amount_minor'], 1994080000000);
  });

  test('loyers : base, Silver puis Silver avec Bailleur', () async {
    await fund(2000000000);
    await dao.buy('p16');
    await fund(0);
    advance(1);
    expect(await balance(), 225000);

    expect(await dao.selectCard('silver'), ImmoResult.done);
    advance(1);
    expect(await balance(), 225000 + 231750);

    await fund(2000000000);
    for (final property in catalog.where((property) => property.tier == 1)) {
      expect(await dao.buy(property.id), ImmoResult.done);
    }
    expect((await dao.load()).badges, contains('landlord'));
    expect(
      await dao.toggleEquippedBadge(cardId: 'silver', badgeId: 'landlord'),
      ImmoResult.done,
    );
    await fund(0);
    advance(1);
    await dao.load();
    final last = (await database.query(
      'rent_ledger',
      where: "property_id = 'p16'",
      orderBy: 'id DESC',
      limit: 1,
    )).single;
    expect(last['amount_minor'], 234000);
    expect(
      await database.query(
        'taxable_income_events',
        where: 'source = ?',
        whereArgs: ['realEstate'],
      ),
      isNotEmpty,
    );
  });

  test('la carte Légende verse le loyer avec son bonus sans plafond', () async {
    await fund(1500000000000);
    expect(await dao.buy('p77'), ImmoResult.done);
    await fund(0);
    await database.update('immo_profile', {
      'selected_card_id': 'legend',
    }, where: 'id = 1');
    advance(1);
    expect(await balance(), 9375000000);
  });

  test('rattrapage plafonné et recul d’horloge bloqué', () async {
    await fund(5000000);
    await dao.buy('p01');
    advance(100);
    expect(await balance(), 25000 * maxCatchUpPeriods);

    final latest = now;
    now = now.subtract(const Duration(days: 30));
    expect(await balance(), 25000 * maxCatchUpPeriods);
    expect(await dao.buy('p16'), ImmoResult.clockRollback);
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

  test('les améliorations sont conservées après vente et rachat', () async {
    await fund(45900000);
    await dao.buy('p16');
    await dao.upgrade('p16', 'paint');
    expect(await dao.sell('p16'), ImmoResult.done);

    final sold = await dao.load();
    expect(sold.retainedUpgrades['p16'], {UpgradeType.paint});
    expect(
      sold.marketPriceMinor(
        catalog.singleWhere((property) => property.id == 'p16'),
      ),
      46350000,
    );
    expect(
      await database.query(
        'property_upgrades',
        where: 'property_id = ?',
        whereArgs: ['p16'],
      ),
      hasLength(1),
    );

    await fund(46350000);
    expect(await dao.buy('p16'), ImmoResult.done);
    final repurchasedSnapshot = await dao.load();
    final repurchased = repurchasedSnapshot.owned['p16']!;
    expect(repurchased.upgrades, {UpgradeType.paint});
    expect(repurchased.valueMinor, 46350000);
    expect(repurchased.purchasePriceMinor, 46350000);
    expect(repurchased.upgradeSpendMinor, 0);
    expect(repurchased.capitalGainMinor, 0);

    await fund(2250000);
    expect(await dao.upgrade('p16', 'kitchen'), ImmoResult.done);
    final improvedAgain = (await dao.load()).owned['p16']!;
    expect(improvedAgain.purchasePriceMinor, 46350000);
    expect(improvedAgain.valueMinor, 49950000);
    expect(improvedAgain.upgradeSpendMinor, 2250000);
    expect(improvedAgain.capitalGainMinor, 1350000);
  });

  test(
    'les loyers sont plafonnés au solde autorisé par la carte active',
    () async {
      await fund(5000000);
      expect(await dao.buy('p01'), ImmoResult.done);
      await fund(9999999);

      advance(1);
      await dao.load();
      expect(await balance(), 10000000);
      final rent = (await database.query('rent_ledger')).single;
      expect(rent['amount_minor'], 1);
      expect(rent['capped_minor'], 24999);

      advance(1);
      await dao.load();
      expect(await balance(), 10000000);
      final rentRows = await database.query('rent_ledger');
      expect(rentRows, hasLength(2));
      expect(rentRows.last['amount_minor'], 0);
      expect(rentRows.last['capped_minor'], 25000);
    },
  );

  test('badges débloqués, carte et favoris persistés', () async {
    final seedBatch = database.batch();
    final seededProperties = catalog
        .where((property) => property.id != 'p120')
        .toList();
    for (final property in seededProperties) {
      seedBatch.insert('owned_properties', {
        'property_id': property.id,
        'purchase_price_minor': property.priceMinor,
        'purchased_at': now.millisecondsSinceEpoch,
        'rent_anchor_at': now.millisecondsSinceEpoch,
      });
      seedBatch.insert('property_ledger', {
        'property_id': property.id,
        'kind': 'buy',
        'amount_minor': property.priceMinor,
        'created_at': now.millisecondsSinceEpoch,
      });
    }
    final propertiesWithUpgrades = seededProperties.take(43).toList();
    var upgradeCount = 0;
    for (final property in propertiesWithUpgrades) {
      for (final type in UpgradeType.values) {
        if (upgradeCount == 299) break;
        seedBatch.insert('property_upgrades', {
          'property_id': property.id,
          'upgrade_id': type.id,
          'cost_minor': 0,
          'done_at': now.millisecondsSinceEpoch,
        });
        seedBatch.insert('property_ledger', {
          'property_id': property.id,
          'kind': 'upgrade',
          'upgrade_id': type.id,
          'amount_minor': 0,
          'created_at': now.millisecondsSinceEpoch,
        });
        upgradeCount++;
      }
      if (upgradeCount == 299) break;
    }
    await seedBatch.commit(noResult: true);
    await fund(2250000000000);
    expect(await dao.selectCard('silver'), ImmoResult.cardLocked);
    expect(await dao.selectCard('legend'), ImmoResult.cardLocked);
    expect(await dao.buy('p120'), ImmoResult.done);
    expect(await dao.upgrade('p120', 'paint'), ImmoResult.done);
    expect(upgradeCount, 299);
    expect((await dao.load()).badges, hasLength(10));
    expect(await dao.selectCard('legend'), ImmoResult.done);
    for (final badge in ImmoBadge.badges) {
      expect(
        await dao.toggleEquippedBadge(cardId: 'legend', badgeId: badge.id),
        ImmoResult.done,
      );
    }
    expect(
      await dao.toggleEquippedBadge(
        cardId: 'base',
        badgeId: ImmoBadge.badges.first.id,
      ),
      ImmoResult.done,
    );
    expect(
      await dao.toggleEquippedBadge(cardId: 'base', badgeId: 'landlord'),
      ImmoResult.badgeSlotsFull,
    );
    await dao.toggleFavorite('p16');
    final numbers = (await dao.load()).cardNumbers;

    final reopened = daoFor(database);
    await reopened.initialize(catalog);
    final snapshot = await reopened.load();
    expect(snapshot.selectedCardId, 'legend');
    expect(snapshot.favorites, {'p16'});
    expect(snapshot.cardNumbers, numbers);
    expect(snapshot.equippedBadgesFor('legend'), hasLength(10));
    expect(snapshot.equippedBadgesFor('base'), {'first_roof'});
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
