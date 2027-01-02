import 'package:flutter_test/flutter_test.dart';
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
import 'package:solaris/features/business/data/business_repository.dart';
import 'package:solaris/features/business/data/models/business_models.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;

void main() {
  late Database db;
  late BusinessRepository repository;

  Future<void> run(Database db, List<String> statements) async {
    for (final statement in statements) {
      await db.execute(statement);
    }
  }

  Future<List<Map<String, Object?>>> accounts() =>
      db.query('bank_accounts', orderBy: 'id');

  setUp(() async {
    ffi.sqfliteFfiInit();
    db = await ffi.databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    await run(db, DatabaseMigrationV1.statements);
    await run(db, DatabaseMigrationV2.statements);
    await run(db, DatabaseMigrationV3.statements);
    await run(db, DatabaseMigrationV4.statements);
    await run(db, DatabaseMigrationV5.statements);
    await run(db, DatabaseMigrationV6.statements);
    await run(db, DatabaseMigrationV7.statements);
    await run(db, DatabaseMigrationV8.statements);
    await run(db, DatabaseMigrationV9.statements);
    await run(db, DatabaseMigrationV10.statements);
    await run(db, DatabaseMigrationV11.statements);
    await run(db, DatabaseMigrationV12.statements);
    await run(db, DatabaseMigrationV13.statements);
    await run(db, DatabaseMigrationV14.statements);
    await run(db, DatabaseMigrationV15.statements);
    await run(db, DatabaseMigrationV16.statements);
    await run(db, DatabaseMigrationV17.statements);
    await InitialData.seedIfNeeded(db);
    repository = BusinessRepository(databaseProvider: () async => db);
  });

  tearDown(() => db.close());

  test('acc_business : solde 0 et numéro unique à 12 chiffres', () async {
    expect(DatabaseConstants.dbVersion, 17);
    final data = await repository.read();
    expect(data.balanceMinor, 0);
    expect(data.slotsOwned, 3);
    expect(data.accountNumber, matches(r'^\d{12}$'));
    expect(data.accountNumber.endsWith('5087'), isFalse);
    final numbers = [for (final a in await accounts()) a['account_number']];
    expect(numbers.toSet(), hasLength(numbers.length));
    final row = (await accounts()).singleWhere(
      (a) => a['id'] == DatabaseConstants.accountBusiness,
    );
    expect(row['display_name'], 'Compte Business');
  });

  test('la migration ne touche pas aux comptes existants', () async {
    Iterable<Map<String, Object?>> others(List<Map<String, Object?>> rows) =>
        rows.where((a) => a['id'] != DatabaseConstants.accountBusiness);
    final fresh = await ffi.databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    addTearDown(fresh.close);
    await run(fresh, DatabaseMigrationV1.statements);
    await run(fresh, DatabaseMigrationV2.statements);
    await run(fresh, DatabaseMigrationV3.statements);
    await run(fresh, DatabaseMigrationV4.statements);
    await run(fresh, DatabaseMigrationV5.statements);
    await run(fresh, DatabaseMigrationV6.statements);
    await run(fresh, DatabaseMigrationV7.statements);
    await run(fresh, DatabaseMigrationV8.statements);
    await run(fresh, DatabaseMigrationV9.statements);
    await run(fresh, DatabaseMigrationV10.statements);
    await InitialData.seedIfNeeded(fresh);
    // Une base en version 10 n’a pas encore le Compte Business.
    await fresh.delete(
      'bank_accounts',
      where: 'id = ?',
      whereArgs: [DatabaseConstants.accountBusiness],
    );
    final before = await fresh.query('bank_accounts', orderBy: 'id');
    await run(fresh, DatabaseMigrationV11.statements);
    await run(fresh, DatabaseMigrationV12.statements);
    await run(fresh, DatabaseMigrationV13.statements);
    await run(fresh, DatabaseMigrationV14.statements);
    await run(fresh, DatabaseMigrationV15.statements);
    await run(fresh, DatabaseMigrationV16.statements);
    await run(fresh, DatabaseMigrationV17.statements);
    await InitialData.seedIfNeeded(fresh);
    final after = await fresh.query('bank_accounts', orderBy: 'id');
    expect(others(after).toList(), others(before).toList());
    expect(after, hasLength(before.length + 1));
  });

  test('Dépôt et Retrait atomiques, gratuits et journalisés', () async {
    const deposit = BusinessTransferKind.deposit;
    const withdraw = BusinessTransferKind.withdraw;
    final start = await repository.read();
    expect(await repository.transfer(deposit, 500000), isTrue);
    expect(await repository.transfer(withdraw, 200000), isTrue);
    var data = await repository.read();
    expect(data.balanceMinor, 300000);
    expect(data.checkingBalanceMinor, start.checkingBalanceMinor - 300000);

    expect(await repository.transfer(withdraw, 300001), isFalse);
    expect(await repository.transfer(deposit, -100), isFalse);
    data = await repository.read();
    expect(data.balanceMinor, 300000);

    final journal = await db.query('bank_transfers', orderBy: 'id');
    expect(journal.map((r) => r['kind']), ['deposit', 'withdraw']);
    expect(journal.map((r) => r['amount_minor']), [500000, 200000]);
  });

  test('achat d’emplacements : débit, +30 % et journal', () async {
    expect(await repository.buySlot(), SlotPurchaseResult.insufficientFunds);
    await repository.transfer(BusinessTransferKind.deposit, 230000);
    expect(await repository.buySlot(), SlotPurchaseResult.success);
    expect(await repository.buySlot(), SlotPurchaseResult.success);
    expect(await repository.buySlot(), SlotPurchaseResult.insufficientFunds);
    final data = await repository.read();
    expect(data.slotsOwned, 5);
    expect(data.balanceMinor, 0);
    expect(data.nextSlotPriceMinor, BigInt.from(169000));
    final ledger = await db.query('business_slot_ledger', orderBy: 'id');
    expect(ledger.map((r) => r['amount_minor']), [100000, 130000]);
    await expectLater(db.delete('business_slot_ledger'), throwsA(anything));
  });

  test('achats d’emplacements plafonnés à 8', () async {
    await db.update('business_state', {'slots_owned': 8}, where: 'id = 1');
    expect(await repository.buySlot(), SlotPurchaseResult.maxSlotsReached);
  });

  test(
    'achat d’emplacement bloqué quand seulement 3 catégories restent',
    () async {
      var index = 0;
      for (final category in [
        'restaurant',
        'boulangerie',
        'boutique',
        'transport',
        'technologie',
        'agriculture',
      ]) {
        await db.insert('business_companies', {
          'id': 'company-$index',
          'category': category,
          'name': category,
          'created_at_ms': index,
        });
        index++;
      }
      await repository.transfer(BusinessTransferKind.deposit, 500000);
      expect(
        await repository.buySlot(),
        SlotPurchaseResult.minimumCategoriesRequired,
      );
    },
  );

  test(
    'réconcilie une Holding active sans écraser une entreprise existante',
    () async {
      await db.insert('business_companies', {
        'id': 'holding',
        'category': 'restaurant',
        'name': 'Restaurant existant',
        'created_at_ms': 100,
      });
      await db.insert('holding_state', {
        'id': 1,
        'name': 'Solaris Capital',
        'current_stage': 0,
        'status': 'en_cours',
        'stage_started_at_ms': 200,
        'stage_ends_at_ms': 200 + 12 * 60 * 60 * 1000,
        'pause_started_at_ms': null,
        'reserved_budget_minor': 0,
        'remaining_reserve_minor': 0,
        'cash_minor': 0,
        'realized_gains_minor': 0,
        'realized_losses_minor': 0,
        'fees_minor': 0,
        'dividends_total_minor': 0,
        'acquisition_cost_minor': 0,
        'created_at_ms': 200,
        'updated_at_ms': 200,
      });

      final snapshot = await repository.read();
      final rows = await db.query(
        'business_companies',
        orderBy: 'created_at_ms, id',
      );

      expect(rows, hasLength(2));
      expect(
        rows.singleWhere((row) => row['category'] == 'restaurant')['name'],
        'Restaurant existant',
      );
      final holding = snapshot.companies.singleWhere(
        (company) => company.category.name == 'holding',
      );
      expect(holding.name, 'Solaris Capital');
      expect(holding.displayName, 'Solaris Capital');
      expect(snapshot.slotsUsed, 2);
    },
  );

  test('réconcilie une Holding active sans collision de clé', () async {
    await db.insert('holding_state', {
      'id': 1,
      'name': 'Solaris Capital',
      'current_stage': 0,
      'status': 'en_cours',
      'stage_started_at_ms': 200,
      'stage_ends_at_ms': 200 + 12 * 60 * 60 * 1000,
      'pause_started_at_ms': null,
      'reserved_budget_minor': 0,
      'remaining_reserve_minor': 0,
      'cash_minor': 0,
      'realized_gains_minor': 0,
      'realized_losses_minor': 0,
      'fees_minor': 0,
      'dividends_total_minor': 0,
      'acquisition_cost_minor': 0,
      'created_at_ms': 200,
      'updated_at_ms': 200,
    });

    final snapshot = await repository.read();
    final holdingRows = await db.query(
      'business_companies',
      where: 'category = ?',
      whereArgs: ['holding'],
    );

    expect(holdingRows, hasLength(1));
    expect(holdingRows.single['id'], 'holding');
    expect(holdingRows.single['name'], 'Solaris Capital');
    expect(snapshot.slotsUsed, 1);
  });
}
