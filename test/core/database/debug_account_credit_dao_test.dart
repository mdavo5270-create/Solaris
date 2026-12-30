import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/database/daos/debug_account_credit_dao.dart';
import 'package:solaris/core/database/database_constants.dart';
import 'package:solaris/core/database/migrations/database_migration_v1.dart';
import 'package:solaris/core/database/migrations/database_migration_v14.dart';
import 'package:solaris/core/database/migrations/database_migration_v15.dart';
import 'package:solaris/core/database/migrations/database_migration_v2.dart';
import 'package:solaris/core/database/seeds/initial_data.dart';
import 'package:solaris/core/engine/account_balance_events.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;

void main() {
  late Database db;
  late DebugAccountCreditDao dao;

  setUpAll(() {
    ffi.sqfliteFfiInit();
  });

  setUp(() async {
    db = await ffi.databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    for (final migration in [
      DatabaseMigrationV1.statements,
      DatabaseMigrationV2.statements,
    ]) {
      for (final statement in migration) {
        await db.execute(statement);
      }
    }
    await InitialData.seedIfNeeded(db);
    final before = await db.query(
      'bank_accounts',
      columns: const ['id', 'balance_minor'],
      orderBy: 'id',
    );
    for (final migration in [
      DatabaseMigrationV14.statements,
      DatabaseMigrationV15.statements,
    ]) {
      for (final statement in migration) {
        await db.execute(statement);
      }
    }
    final after = await db.query(
      'bank_accounts',
      columns: const ['id', 'balance_minor'],
      orderBy: 'id',
    );
    expect(after, before);
    dao = DebugAccountCreditDao(databaseProvider: () async => db);
  });

  tearDown(() => db.close());

  test('crédite les cinq comptes via ledger et reste idempotent', () async {
    final events = <void>[];
    final subscription = AccountBalanceEvents.stream.listen(events.add);
    addTearDown(subscription.cancel);

    final firstCredit = await dao.creditAllAccountsToDebugCap();
    expect(
      firstCredit.keys,
      containsAll([
        DatabaseConstants.accountChecking,
        DatabaseConstants.accountStocks,
        DatabaseConstants.accountImmobilier,
        DatabaseConstants.accountCrypto,
        DatabaseConstants.accountBusiness,
      ]),
    );
    final accounts = await db.query(
      'bank_accounts',
      columns: const ['id', 'balance_minor'],
    );
    expect(
      accounts.map((row) => row['balance_minor']),
      everyElement(DebugAccountCreditDao.targetBalanceMinor.toInt()),
    );
    expect(await db.query('debug_account_credit_ledger'), hasLength(5));

    final secondCredit = await dao.creditAllAccountsToDebugCap();
    await Future<void>.delayed(Duration.zero);
    expect(secondCredit, isEmpty);
    expect(await db.query('debug_account_credit_ledger'), hasLength(5));
    expect(events, hasLength(1));
  });

  test(
    'ne réduit pas un solde supérieur au plafond et refuse les mutations du ledger',
    () async {
      const aboveCap = 10000000000000001;
      await db.update(
        'bank_accounts',
        {'balance_minor': aboveCap},
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountChecking],
      );

      final credited = await dao.creditAllAccountsToDebugCap();
      expect(credited.containsKey(DatabaseConstants.accountChecking), isFalse);
      final checking = await db.query(
        'bank_accounts',
        columns: const ['balance_minor'],
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountChecking],
      );
      expect(checking.single['balance_minor'], aboveCap);
      await expectLater(
        db.update('debug_account_credit_ledger', {'note': 'changed'}),
        throwsA(anything),
      );
      await expectLater(
        db.delete('debug_account_credit_ledger'),
        throwsA(anything),
      );
    },
  );
}
