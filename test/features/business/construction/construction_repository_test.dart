import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/database/database_constants.dart';
import 'package:solaris/core/database/migrations/database_migration_v1.dart';
import 'package:solaris/core/database/migrations/database_migration_v11.dart';
import 'package:solaris/core/database/migrations/database_migration_v12.dart';
import 'package:solaris/core/database/migrations/database_migration_v17.dart';
import 'package:solaris/core/database/migrations/database_migration_v2.dart';
import 'package:solaris/core/database/seeds/initial_data.dart';
import 'package:solaris/features/business/construction/data/construction_catalog_loader.dart';
import 'package:solaris/features/business/construction/data/construction_repository.dart';
import 'package:solaris/features/business/construction/data/models/construction_models.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late ConstructionCatalog catalog;
  late ConstructionRepository repository;

  Future<void> run(List<String> statements) async {
    for (final statement in statements) {
      await db.execute(statement);
    }
  }

  Future<void> setBusinessBalance(int minor) async {
    await db.update(
      'bank_accounts',
      {'balance_minor': minor},
      where: 'id = ?',
      whereArgs: [DatabaseConstants.accountBusiness],
    );
  }

  Future<int> businessBalance() async {
    final rows = await db.query(
      'bank_accounts',
      columns: const ['balance_minor'],
      where: 'id = ?',
      whereArgs: [DatabaseConstants.accountBusiness],
    );
    return rows.single['balance_minor']! as int;
  }

  setUpAll(() async {
    catalog = await const ConstructionCatalogLoader().load();
  });

  setUp(() async {
    ffi.sqfliteFfiInit();
    db = await ffi.databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    await run(DatabaseMigrationV1.statements);
    await run(DatabaseMigrationV2.statements);
    await InitialData.seedIfNeeded(db);
    await run(DatabaseMigrationV11.statements);
    await run(DatabaseMigrationV12.statements);
    await run(DatabaseMigrationV17.statements);
    await InitialData.seedIfNeeded(db);
    repository = ConstructionRepository(
      catalog: catalog,
      databaseProvider: () async => db,
    );
  });

  tearDown(() => db.close());

  test('fondation, achats, chantier, vente et capitalisation', () async {
    await setBusinessBalance(100000000);
    const startedAt = 1700000000000;

    expect(
      await repository.foundCompany(name: '', nowMs: startedAt),
      ConstructionOperationResult.success,
    );
    expect(await businessBalance(), 95500000);
    var businessCompanies = await db.query('business_companies');
    expect(businessCompanies.single['category'], 'construction');
    expect(businessCompanies.single['name'], 'Construction de Joueur');

    expect(
      await repository.renameCompany(
        name: 'Solaris Bâtiment',
        nowMs: startedAt + 1,
      ),
      ConstructionOperationResult.success,
    );
    expect(await businessBalance(), 95500000 - 25000);
    businessCompanies = await db.query('business_companies');
    expect(businessCompanies.single['name'], 'Solaris Bâtiment');

    const materials = {
      ConstructionResource.builders: 4,
      ConstructionResource.metal: 4,
      ConstructionResource.wood: 50,
      ConstructionResource.concrete: 170,
    };
    expect(
      await repository.buyResources(
        quantities: materials,
        nowMs: startedAt + 2,
      ),
      ConstructionOperationResult.success,
    );
    expect(await businessBalance(), 95500000 - 25000 - 8345000);

    expect(
      await repository.startJob(
        buildingId: 'private_house',
        nowMs: startedAt + 3,
      ),
      ConstructionOperationResult.success,
    );
    expect(await businessBalance(), 95500000 - 25000 - 8345000 - 18655000);
    final job = (await db.query('construction_jobs')).single;
    expect(job['ends_at_ms'], startedAt + 3 + 10800000);
    final inventory = {
      for (final row in await db.query('construction_inventory'))
        row['resource_id']: row['quantity'],
    };
    expect(inventory['builders'], 0);
    expect(inventory['wood'], 0);

    expect(
      await repository.sellJob(
        jobId: job['id']! as int,
        nowMs: startedAt + 3 + 1,
      ),
      ConstructionOperationResult.notReady,
    );
    final endAt = startedAt + 3 + 10800000;
    expect(
      await repository.sellJob(jobId: job['id']! as int, nowMs: endAt),
      ConstructionOperationResult.success,
    );
    expect(
      await businessBalance(),
      95500000 - 25000 - 8345000 - 18655000 + 32400000,
    );

    final snapshot = await repository.read(nowMs: endAt);
    expect(snapshot.totalGainsMinor, 5400000);
    expect(snapshot.capitalizationMinor, 9900000);
    expect(snapshot.deliveredJobs, 1);
    expect(snapshot.averageProfitPerHourMinor, 1800000);
    expect(snapshot.jobs.single.sold, isTrue);
    final taxEvents = await db.query(
      'taxable_income_events',
      where: 'source = ?',
      whereArgs: ['construction'],
    );
    expect(taxEvents.single['amount_minor'], 5400000);

    final ledger = await db.query('construction_ledger', orderBy: 'id');
    expect(ledger.map((row) => row['event_type']).toList(), [
      'founding',
      'rename',
      'resource_purchase',
      'resource_purchase',
      'resource_purchase',
      'resource_purchase',
      'site_fee',
      'sale',
    ]);
    await expectLater(
      db.update('construction_ledger', {'amount_minor': 1}),
      throwsA(anything),
    );
    await expectLater(db.delete('construction_ledger'), throwsA(anything));
  });

  test('insuffisance de fonds ne laisse aucun achat partiel', () async {
    await setBusinessBalance(catalog.creationCostMinor);
    const now = 1700000000000;
    expect(
      await repository.foundCompany(name: 'Chantier', nowMs: now),
      ConstructionOperationResult.success,
    );
    final ledgerBefore = await db.query('construction_ledger');
    expect(
      await repository.buyResources(
        quantities: const {ConstructionResource.builders: 4},
        nowMs: now + 1,
      ),
      ConstructionOperationResult.insufficientFunds,
    );
    expect(await businessBalance(), 0);
    expect(await db.query('construction_ledger'), ledgerBefore);
    expect(
      (await db.query(
        'construction_inventory',
        where: 'resource_id = ?',
        whereArgs: ['builders'],
      )).single['quantity'],
      0,
    );
  });

  test('horloge reculée refuse renommage et lecture', () async {
    await setBusinessBalance(10000000);
    const now = 1700000000000;
    expect(
      await repository.foundCompany(name: 'Chantier', nowMs: now),
      ConstructionOperationResult.success,
    );
    final before = await db.query('construction_ledger');
    expect(
      await repository.renameCompany(name: 'Temps', nowMs: now - 1),
      ConstructionOperationResult.clockRollback,
    );
    final snapshot = await repository.read(nowMs: now - 1);
    expect(snapshot.clockRollback, isTrue);
    expect(await db.query('construction_ledger'), before);
    expect(await businessBalance(), 5500000);
  });

  test('clôture bloque si un chantier terminé n’est pas vendu', () async {
    await setBusinessBalance(10000000);
    const now = 1700000000000;
    expect(
      await repository.foundCompany(name: 'Chantier', nowMs: now),
      ConstructionOperationResult.success,
    );
    await db.insert('construction_jobs', {
      'building_id': 'b01',
      'started_at_ms': now,
      'ends_at_ms': now + 1,
      'cost_minor': 500000,
      'sale_minor': 600000,
      'profit_minor': 100000,
      'status': 'building',
    });

    expect(await repository.closeCompany(nowMs: now + 2), -1);
    expect(await db.query('construction_companies'), hasLength(1));
  });

  test('clôture rembourse 30 %, conserve les chantiers vendus', () async {
    await setBusinessBalance(10000000);
    const now = 1700000000000;
    expect(
      await repository.foundCompany(name: 'Chantier', nowMs: now),
      ConstructionOperationResult.success,
    );
    expect(
      await repository.buyResources(
        quantities: const {ConstructionResource.builders: 1},
        nowMs: now + 1,
      ),
      ConstructionOperationResult.success,
    );
    await db.insert('construction_jobs', {
      'building_id': 'b01',
      'started_at_ms': now,
      'ends_at_ms': now + 1,
      'cost_minor': 500000,
      'sale_minor': 600000,
      'profit_minor': 100000,
      'status': 'sold',
    });
    expect(await repository.closeCompany(nowMs: now + 2), 1350000);
    expect(await businessBalance(), 10000000 - 4500000 - 500000 + 1350000);
    expect(await db.query('construction_companies'), isEmpty);
    expect(await db.query('business_companies'), isEmpty);
    expect(await db.query('construction_jobs'), hasLength(1));
    final inventory = await db.query('construction_inventory');
    expect(inventory.every((row) => row['quantity'] == 0), isTrue);
    expect(
      (await db.query('construction_ledger')).last['event_type'],
      'closure_refund',
    );
  });
}
