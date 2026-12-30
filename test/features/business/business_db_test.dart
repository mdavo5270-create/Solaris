import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/database/database_constants.dart';
import 'package:solaris/core/database/migrations/database_migration_v1.dart';
import 'package:solaris/core/database/migrations/database_migration_v11.dart';
import 'package:solaris/core/database/migrations/database_migration_v12.dart';
import 'package:solaris/core/database/migrations/database_migration_v14.dart';
import 'package:solaris/core/database/migrations/database_migration_v15.dart';
import 'package:solaris/core/database/migrations/database_migration_v2.dart';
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
    await InitialData.seedIfNeeded(db);
    await run(db, DatabaseMigrationV11.statements);
    await run(db, DatabaseMigrationV12.statements);
    await run(db, DatabaseMigrationV14.statements);
    await run(db, DatabaseMigrationV15.statements);
    await InitialData.seedIfNeeded(db);
    repository = BusinessRepository(databaseProvider: () async => db);
  });

  tearDown(() => db.close());

  test('acc_business : solde 0 et numéro unique à 12 chiffres', () async {
    expect(DatabaseConstants.dbVersion, 15);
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
    await run(fresh, DatabaseMigrationV14.statements);
    await run(fresh, DatabaseMigrationV15.statements);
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
}
