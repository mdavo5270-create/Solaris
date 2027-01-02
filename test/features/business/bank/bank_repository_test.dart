import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/database/database_constants.dart';
import 'package:solaris/core/database/migrations/database_migration_v1.dart';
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
import 'package:solaris/core/database/migrations/database_migration_v12.dart';
import 'package:solaris/core/database/migrations/database_migration_v13.dart';
import 'package:solaris/core/database/migrations/database_migration_v14.dart';
import 'package:solaris/core/database/migrations/database_migration_v15.dart';
import 'package:solaris/core/database/migrations/database_migration_v16.dart';
import 'package:solaris/core/database/migrations/database_migration_v17.dart';
import 'package:solaris/core/database/seeds/initial_data.dart';
import 'package:solaris/core/engine/account_balance_events.dart';
import 'package:solaris/features/business/bank/bank_engine.dart';
import 'package:solaris/features/business/bank/bank_repository.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;

void main() {
  late Database db;
  late int now;
  late BankRepository repository;

  const migrations = [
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

  setUp(() async {
    ffi.sqfliteFfiInit();
    db = await ffi.databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    for (final migration in migrations) {
      for (final statement in migration) {
        await db.execute(statement);
      }
    }
    await InitialData.seedIfNeeded(db);
    now = 1700000000000;
    repository = BankRepository(
      databaseProvider: () async => db,
      clock: () => now,
    );
  });

  tearDown(() => db.close());

  Future<void> setBusinessBalance(int amount) => db.update(
    'bank_accounts',
    {'balance_minor': amount},
    where: 'id = ?',
    whereArgs: [DatabaseConstants.accountBusiness],
  );

  test('la capacité niveau 35 reste entière et sûre sur le web', () {
    expect(BankRules.capacity(35), lessThan(BigInt.one << 53));
    expect(BankRules.capacityMinor(35), greaterThan(0));
  });

  test('refuse l’ouverture sans emplacement libre', () async {
    await setBusinessBalance(BankRules.openingMinor);
    for (var index = 0; index < 3; index++) {
      await db.insert('business_companies', {
        'id': 'existing-$index',
        'category': 'existing-$index',
        'name': 'Entreprise $index',
        'created_at_ms': now,
      });
    }

    expect(await repository.open('Banque'), BankOpenResult.noSlot);
    expect(await db.query('bank_company'), isEmpty);
  });

  test(
    'ouverture débite le compte et écritures sont journalisées/notifiées',
    () async {
      await setBusinessBalance(3 * BankRules.openingMinor);
      var notifications = 0;
      final subscription = AccountBalanceEvents.stream.listen((_) {
        notifications++;
      });
      addTearDown(subscription.cancel);

      expect(await repository.open('Banque du joueur'), BankOpenResult.opened);
      await Future<void>.delayed(Duration.zero);

      expect(notifications, 1);
      final company = (await db.query('bank_company')).single;
      expect(company['id'], 1);
      expect(company['status'], 'active');
      final businessCompany = (await db.query(
        'business_companies',
        where: 'category = ?',
        whereArgs: ['banque'],
      )).single;
      expect(businessCompany['name'], 'Banque du joueur');
      expect(
        (await db.query(
          'bank_accounts',
          columns: const ['balance_minor'],
          where: 'id = ?',
          whereArgs: [DatabaseConstants.accountBusiness],
        )).single['balance_minor'],
        3 * BankRules.openingMinor - BankRules.openingMinor,
      );
      final accountLedger = await db.query('account_ledger');
      expect(accountLedger.single['amount_minor'], -BankRules.openingMinor);
      expect(accountLedger.single['event_type'], 'bank');

      await expectLater(
        db.insert('bank_company', {
          'id': 2,
          'status': 'active',
          'level': 1,
          'equity_minor': 0,
          'deposits_minor': 0,
          'invested_minor': 0,
          'last_cycle_ms': now,
        }),
        throwsA(isA<DatabaseException>()),
      );
    },
  );

  test('le recul d’horloge ne décale pas last_cycle_ms', () async {
    await setBusinessBalance(BankRules.openingMinor * 2);
    await repository.open('Banque');
    final oldCycle = (await db.query('bank_company')).single['last_cycle_ms'];

    now -= BankRules.cycleMs;
    await repository.advance();

    final current = (await db.query('bank_company')).single;
    expect(current['last_cycle_ms'], oldCycle);
    expect(current['cycle_count'], 0);
  });

  test('rattrapage de plus de sept jours traite au plus 504 cycles', () async {
    await setBusinessBalance(BankRules.openingMinor * 2);
    await repository.open('Banque');
    now += 8 * Duration.millisecondsPerDay;

    final current = await repository.advance();

    expect(current!['cycle_count'], BankRules.maxCatchUp);
    expect(
      current['last_cycle_ms'],
      1700000000000 + BankRules.maxCatchUp * BankRules.cycleMs,
    );
    final taxEvents = await db.query('taxable_income_events');
    expect(taxEvents, isNotEmpty);
    expect(taxEvents.every((row) => row['source'] == 'bank'), isTrue);
  });

  test(
    'un agrandissement fini pendant le rattrapage intervient au cycle suivant',
    () async {
      await setBusinessBalance(BankRules.openingMinor * 3);
      await repository.open('Banque');
      expect(await repository.expand(), isNull);
      now += 80 * 60 * 1000;

      final current = await repository.advance();
      final completion = (await db.query(
        'bank_ledger',
        where: 'event_type = ?',
        whereArgs: ['upgrade_completed'],
      )).single;

      expect(current!['level'], 2);
      expect(
        completion['created_at_ms'],
        1700000000000 + 2 * BankRules.cycleMs,
      );
    },
  );

  test(
    'la faillite est persistée et expand ne provoque pas de crash',
    () async {
      await setBusinessBalance(BankRules.openingMinor * 2);
      await repository.open('Banque');
      await db.update('bank_company', {'equity_minor': 0}, where: 'id = 1');

      expect(await repository.expand(), contains('faillite'));
      expect((await db.query('bank_company')).single['status'], 'bankrupt');
      expect(
        await db.query(
          'bank_ledger',
          where: 'event_type = ?',
          whereArgs: ['bankruptcy'],
        ),
        hasLength(1),
      );
      expect(
        await db.query(
          'business_companies',
          where: 'category = ?',
          whereArgs: ['banque'],
        ),
        isEmpty,
      );
    },
  );

  test('la clôture ne crédite que fonds propres réellement restants', () async {
    await setBusinessBalance(3 * BankRules.openingMinor);
    await repository.open('Banque');
    expect(await repository.close(), BankRules.equityMinor);

    final account = (await db.query(
      'bank_accounts',
      columns: const ['balance_minor'],
      where: 'id = ?',
      whereArgs: [DatabaseConstants.accountBusiness],
    )).single;
    final ledger = await db.query('account_ledger', orderBy: 'id');
    final company = (await db.query('bank_company')).single;

    expect(account['balance_minor'], 5 * BankRules.openingMinor ~/ 2);
    expect(ledger.map((row) => row['amount_minor']), [
      -BankRules.openingMinor,
      BankRules.equityMinor,
    ]);
    expect(company['status'], 'closed');
  });
}
