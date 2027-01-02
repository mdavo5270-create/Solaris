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
import 'package:solaris/features/profil/taxes/application/tax_service.dart';
import 'package:solaris/features/profil/taxes/data/tax_repository.dart';
import 'package:solaris/features/profil/taxes/data/tax_models.dart';
import 'package:solaris/features/profil/taxes/rules/tax_rules.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;

void main() {
  late Database db;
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

  Future<void> runMigrations(
    DatabaseExecutor executor,
    int from,
    int to,
  ) async {
    for (var version = from + 1; version <= to; version++) {
      for (final statement in migrations[version - 1]) {
        await executor.execute(statement);
      }
    }
  }

  setUp(() async {
    ffi.sqfliteFfiInit();
    db = await ffi.databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    await runMigrations(db, 0, 17);
    await InitialData.seedIfNeeded(db);
  });

  tearDown(() => db.close());

  test('les taux centraux calculent exactement les montants fiscaux', () {
    expect(
      TaxRules.taxDue(
        taxableMinor: BigInt.from(100000),
        rateBps: TaxSource.bank.rateBps,
      ),
      BigInt.from(25000),
    );
    expect(
      TaxRules.taxDue(
        taxableMinor: BigInt.from(50000),
        rateBps: TaxSource.crypto.rateBps,
      ),
      BigInt.from(7500),
    );
    expect(
      TaxRules.taxDue(
        taxableMinor: BigInt.one << 100,
        rateBps: TaxSource.holding.rateBps,
      ),
      (BigInt.one << 100) * BigInt.from(2000) ~/ BigInt.from(10000),
    );
  });

  test('agrège par module, paie via ledger et conserve l’historique', () async {
    const at = 1704067200000;
    await db.update(
      'bank_accounts',
      {'balance_minor': 100000},
      where: 'id = ?',
      whereArgs: [DatabaseConstants.accountChecking],
    );
    await db.transaction((txn) async {
      await TaxService.recordTaxableEvent(
        txn,
        source: TaxSource.bank,
        reference: 'bank-ref-1',
        description: 'Intérêt bancaire',
        amountMinor: 100000,
        atMs: at,
      );
      await TaxService.recordTaxableEvent(
        txn,
        source: TaxSource.crypto,
        reference: 'crypto-ref-1',
        description: 'Plus-value crypto',
        amountMinor: 50000,
        atMs: at,
      );
      final duplicate = await TaxService.recordTaxableEvent(
        txn,
        source: TaxSource.bank,
        reference: 'bank-ref-1',
        description: 'Intérêt bancaire',
        amountMinor: 100000,
        atMs: at,
      );
      expect(duplicate, isNotNull);
    });

    final repository = TaxRepository(databaseProvider: () async => db);
    final before = await repository.read(nowMs: at);
    expect(before.dueMinor, BigInt.from(32500));
    expect(before.outstandingMinor, BigInt.from(32500));
    expect(
      before.sources.singleWhere((s) => s.source == TaxSource.bank).dueMinor,
      BigInt.from(25000),
    );
    expect(
      await repository.payAllDue(nowMs: at + 86400000),
      TaxPaymentResult.paid,
    );

    final after = await repository.read(nowMs: at + 86400000);
    expect(after.dueMinor, BigInt.from(32500));
    expect(after.paidMinor, BigInt.from(32500));
    expect(after.outstandingMinor, BigInt.zero);
    expect(after.payments, hasLength(1));
    expect(after.payments.single.amountMinor, BigInt.from(32500));
    expect(
      (await db.query('account_ledger')).single['event_type'],
      'tax_payment',
    );
    expect((await db.query('tax_payment_allocations')), hasLength(2));
    expect(
      (await db.query(
        'bank_accounts',
        columns: const ['balance_minor'],
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountChecking],
      )).single['balance_minor'],
      67500,
    );
  });

  test(
    'solde insuffisant ne débite rien et ne crée pas d’historique',
    () async {
      const at = 1704067200000;
      await db.update(
        'bank_accounts',
        {'balance_minor': 1},
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountChecking],
      );
      await db.transaction((txn) async {
        await TaxService.recordTaxableEvent(
          txn,
          source: TaxSource.business,
          reference: 'business-ref',
          description: 'Gain entreprise',
          amountMinor: 100000,
          atMs: at,
        );
      });
      final repository = TaxRepository(databaseProvider: () async => db);

      expect(
        await repository.payAllDue(nowMs: at),
        TaxPaymentResult.insufficientFunds,
      );
      expect((await db.query('tax_payments')), isEmpty);
      expect((await db.query('tax_payment_allocations')), isEmpty);
      expect(
        (await db.query(
          'bank_accounts',
          columns: const ['balance_minor'],
          where: 'id = ?',
          whereArgs: [DatabaseConstants.accountChecking],
        )).single['balance_minor'],
        1,
      );
    },
  );

  test(
    'refuse un événement taxable supérieur à la plage entière sûre',
    () async {
      await expectLater(
        TaxService.recordTaxableEvent(
          db,
          source: TaxSource.crypto,
          reference: 'overflow',
          description: 'test',
          amountMinor: 1 << 53,
          atMs: 1704067200000,
        ),
        throwsA(isA<StateError>()),
      );
    },
  );

  test('migration v16 → v17 conserve intégralement la Holding', () async {
    final legacy = await ffi.databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    addTearDown(legacy.close);
    await runMigrations(legacy, 0, 16);
    await InitialData.seedIfNeeded(legacy);
    final state = {
      'id': 1,
      'name': 'Holding conservée',
      'current_stage': 2,
      'status': 'en_cours',
      'stage_started_at_ms': 100,
      'stage_ends_at_ms': 200,
      'reserved_budget_minor': 300,
      'remaining_reserve_minor': 250,
      'cash_minor': 50,
      'created_at_ms': 10,
      'updated_at_ms': 100,
    };
    await legacy.insert('holding_state', state);
    final target = {
      'ticker': 'MIGR',
      'rank': 1,
      'total_shares': 100,
      'float_shares': 50,
      'min_required_shares': 50,
      'already_owned_shares': 0,
      'ref_price_minor': 1000,
      'status': 'en_attente',
    };
    await legacy.insert('holding_targets', target);
    await runMigrations(legacy, 16, 17);

    final preservedState = (await legacy.query('holding_state')).single;
    for (final entry in state.entries) {
      expect(preservedState[entry.key], entry.value);
    }
    final preservedTarget = (await legacy.query('holding_targets')).single;
    for (final entry in target.entries) {
      expect(preservedTarget[entry.key], entry.value);
    }
    expect(await legacy.query('taxable_income_events'), isEmpty);
  });
}
