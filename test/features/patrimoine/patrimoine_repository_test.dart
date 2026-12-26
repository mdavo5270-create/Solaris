import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/database/database_constants.dart';
import 'package:solaris/core/database/migrations/database_migration_v1.dart';
import 'package:solaris/core/database/migrations/database_migration_v10.dart';
import 'package:solaris/features/patrimoine/data/models/patrimoine_models.dart';
import 'package:solaris/features/patrimoine/data/patrimoine_repository.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;

CatalogItem _item(String id, PatrimoineCategory category, int price) =>
    CatalogItem(
      id: id,
      name: id,
      brand: id,
      category: category,
      tier: 'Test',
      rarity: 'rare',
      priceCents: price,
      rating: 4,
    );

void main() {
  late Database db;
  late PatrimoineRepository repository;
  final car = _item('voiture_001', PatrimoineCategory.voiture, 1000);
  final stamp = _item('timbre_001', PatrimoineCategory.timbre, 1000);

  setUpAll(() {
    ffi.sqfliteFfiInit();
    databaseFactory = ffi.databaseFactoryFfi;
  });

  setUp(() async {
    // Base en v9 réduite aux comptes, puis mise à niveau vers la v10.
    db = await openDatabase(
      inMemoryDatabasePath,
      version: 1,
      singleInstance: false,
      onCreate: (db, _) async {
        await db.execute(DatabaseMigrationV1.statements.first);
        await db.insert('bank_accounts', {
          'id': DatabaseConstants.accountChecking,
          'balance_minor': 3000,
        });
        for (final statement in DatabaseMigrationV10.statements) {
          await db.execute(statement);
        }
      },
    );
    repository = PatrimoineRepository(databaseProvider: () async => db);
  });

  tearDown(() => db.close());

  test('achat puis revente : solde et journal cohérents', () async {
    expect(DatabaseConstants.dbVersion, greaterThanOrEqualTo(10));
    expect(await repository.buy(car), PurchaseResult.success);
    var snapshot = await repository.read();
    expect(snapshot.balanceCents, 2000);
    expect(snapshot.owned.single.purchasePriceCents, 1000);

    final id = snapshot.owned.single.id;
    expect(await repository.sell(id), SaleResult.success);
    expect(await repository.sell(id), SaleResult.notOwned);
    snapshot = await repository.read();
    expect(snapshot.balanceCents, 2750);
    expect(snapshot.owned, isEmpty);

    final ledger = await db.query('patrimoine_ledger', orderBy: 'rowid');
    expect(ledger.map((row) => row['event_type']), ['BUY', 'SELL']);
    expect(ledger.map((row) => row['amount_cents']), [1000, 750]);
    expect(ledger.map((row) => row['balance_after_cents']), [2000, 2750]);
    await expectLater(db.delete('patrimoine_ledger'), throwsA(anything));
    await expectLater(
      db.update('patrimoine_ledger', {'amount_cents': 1}),
      throwsA(anything),
    );
  });

  test('refus si le solde est insuffisant, sans écriture', () async {
    final jet = _item('aeronef_001', PatrimoineCategory.aeronef, 3001);
    expect(await repository.buy(jet), PurchaseResult.insufficientFunds);
    expect((await repository.read()).balanceCents, 3000);
    expect(await db.query('patrimoine_ledger'), isEmpty);
  });

  test('véhicules multiples, collection unique puis rachetable', () async {
    expect(await repository.buy(stamp), PurchaseResult.success);
    expect(await repository.buy(stamp), PurchaseResult.alreadyOwned);
    expect(await repository.buy(car), PurchaseResult.success);
    expect(await repository.buy(car), PurchaseResult.success);

    final owned = (await repository.read()).owned;
    expect(owned, hasLength(3));
    final ownedStamp = owned.firstWhere((item) => item.itemId == stamp.id);
    expect(await repository.sell(ownedStamp.id), SaleResult.success);
    expect((await repository.read()).balanceCents, 850);
    // L’index partiel n’interdit que deux exemplaires actifs.
    await db.update('bank_accounts', {'balance_minor': 1000});
    expect(await repository.buy(stamp), PurchaseResult.success);
  });

  test('l’index unique protège aussi hors du service', () async {
    Future<void> insert(String id) => db.insert('patrimoine_owned_items', {
      'id': id,
      'item_id': stamp.id,
      'category': 'timbre',
      'kind': 'collection',
      'purchase_price_cents': 1,
      'purchased_at': 0,
    });
    await insert('a');
    await expectLater(insert('b'), throwsA(anything));
  });
}
