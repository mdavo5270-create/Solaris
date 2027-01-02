import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/database/database_constants.dart';
import 'package:solaris/core/database/migrations/database_migration_v1.dart';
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
import 'package:solaris/core/database/migrations/database_migration_v2.dart';
import 'package:solaris/core/database/migrations/database_migration_v3.dart';
import 'package:solaris/core/database/seeds/initial_data.dart';
import 'package:solaris/features/business/data/business_repository.dart';
import 'package:solaris/features/business/holding/data/holding_dao.dart';
import 'package:solaris/features/business/holding/data/holding_models.dart';
import 'package:solaris/features/business/holding/rules/holding_config.dart';
import 'package:solaris/features/business/holding/rules/holding_rules.dart';
import 'package:solaris/features/investissement/bourse/catalog/stock_definition.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;

void main() {
  late Database db;
  late List<StockDefinition> catalog;
  late int now;

  Future<void> run(Database database, List<String> statements) async {
    for (final statement in statements) {
      await database.execute(statement);
    }
  }

  Future<HoldingDao> createDao() async => HoldingDao(
    catalog: catalog,
    databaseProvider: () async => db,
    clock: () => now,
  );

  setUp(() async {
    ffi.sqfliteFfiInit();
    now = 1_700_000_000_000;
    db = await ffi.databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    for (final migration in [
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
    ]) {
      await run(db, migration);
    }
    await InitialData.seedIfNeeded(db);
    final catalogJson =
        jsonDecode(File('assets/catalogs/stocks.json').readAsStringSync())
            as Map<String, dynamic>;
    catalog = [
      for (final item in catalogJson['stocks'] as List<dynamic>)
        StockDefinition.fromJson(item as Map<String, dynamic>),
    ];

    final top = HoldingRules.topTargets([
      for (final stock in catalog)
        HoldingCompanyShare(
          ticker: stock.ticker,
          totalShares: stock.totalShares,
          floatShares: stock.floatShares,
          currentPriceMinor: stock.initialPriceMinor,
          ownedShares: 0,
          dividendYieldBps: stock.dividendYieldBps,
        ),
    ]);
    final targetTickers = top.map((company) => company.ticker).toSet();
    for (final stock in catalog) {
      final owned = targetTickers.contains(stock.ticker)
          ? HoldingRules.minRequiredShares(stock.floatShares)
          : 0;
      await db.insert('market_state', {
        'ticker': stock.ticker,
        'price_minor': stock.initialPriceMinor,
        'tick': 0,
        'seed': 1,
        'updated_at': now,
        'float_shares': stock.floatShares,
        'available_shares': stock.floatShares - owned,
      });
      if (owned > 0) {
        await db.insert('stock_positions', {
          'ticker': stock.ticker,
          'quantity': owned,
          'average_cost_minor': stock.initialPriceMinor,
        });
      }
    }
    final marked = [
      for (final company in top)
        HoldingCompanyShare(
          ticker: company.ticker,
          totalShares: company.totalShares,
          floatShares: company.floatShares,
          currentPriceMinor: company.currentPriceMinor,
          ownedShares: HoldingRules.minRequiredShares(company.floatShares),
          dividendYieldBps: company.dividendYieldBps,
        ),
    ];
    final stockBalance = HoldingRules.requiredStockCashMinor(marked).toInt();
    await db.update(
      'bank_accounts',
      {'balance_minor': stockBalance},
      where: 'id = ?',
      whereArgs: [DatabaseConstants.accountStocks],
    );
    await db.update(
      'bank_accounts',
      {'balance_minor': HoldingConfig.businessCashRequiredMinor},
      where: 'id = ?',
      whereArgs: [DatabaseConstants.accountBusiness],
    );
  });

  tearDown(() => db.close());

  test('la migration v13→v14 préserve le portefeuille existant', () async {
    final oldDatabase = await ffi.databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    addTearDown(oldDatabase.close);
    for (final migration in [
      DatabaseMigrationV1.statements,
      DatabaseMigrationV2.statements,
      DatabaseMigrationV3.statements,
      DatabaseMigrationV11.statements,
      DatabaseMigrationV12.statements,
      DatabaseMigrationV13.statements,
    ]) {
      await run(oldDatabase, migration);
    }
    await InitialData.seedIfNeeded(oldDatabase);
    await oldDatabase.insert('stock_positions', {
      'ticker': 'KEEP',
      'quantity': 123,
      'average_cost_minor': 456789,
    });

    await run(oldDatabase, DatabaseMigrationV14.statements);

    final existing = await oldDatabase.query(
      'stock_positions',
      where: 'ticker = ?',
      whereArgs: ['KEEP'],
    );
    expect(existing.single['quantity'], 123);
    expect(existing.single['average_cost_minor'], 456789);
    expect(await oldDatabase.query('holding_state'), isEmpty);
    expect(await oldDatabase.query('holding_targets'), isEmpty);
  });

  test(
    'fige exactement le Top 40 initial et interdit une seconde création',
    () async {
      final dao = await createDao();
      final initial = HoldingRules.topTargets([
        for (final stock in catalog)
          HoldingCompanyShare(
            ticker: stock.ticker,
            totalShares: stock.totalShares,
            floatShares: stock.floatShares,
            currentPriceMinor: stock.initialPriceMinor,
            ownedShares: HoldingRules.minRequiredShares(stock.floatShares),
            dividendYieldBps: stock.dividendYieldBps,
          ),
      ]).map((company) => company.ticker).toList();

      expect(await dao.create('Solaris Capital'), HoldingActionResult.success);
      expect(
        await dao.create('Une seconde'),
        HoldingActionResult.alreadyExists,
      );

      final created = await db.query('holding_state', columns: const ['name']);
      expect(created.single['name'], 'Solaris Capital');
      final businessCompany = (await db.query(
        'business_companies',
        where: 'category = ?',
        whereArgs: ['holding'],
      )).single;
      expect(businessCompany['id'], 'holding');
      expect(businessCompany['name'], 'Solaris Capital');
      final businessSnapshot = await BusinessRepository(
        databaseProvider: () async => db,
      ).read();
      expect(businessSnapshot.slotsUsed, 1);
      expect(businessSnapshot.companies.single.name, 'Solaris Capital');
      final outsider = catalog.firstWhere(
        (stock) => !initial.contains(stock.ticker),
      );
      await db.update(
        'market_state',
        {'price_minor': outsider.initialPriceMinor * 1000},
        where: 'ticker = ?',
        whereArgs: [outsider.ticker],
      );
      final snapshot = await dao.read();
      expect(snapshot.targets.map((target) => target.ticker), initial);
      expect(snapshot.targets, hasLength(40));
      expect(await db.query('holding_targets'), hasLength(40));
    },
  );

  test('refuse la création quand tous les emplacements sont occupés', () async {
    const categories = ['restaurant', 'boulangerie', 'boutique'];
    for (var index = 0; index < categories.length; index++) {
      await db.insert('business_companies', {
        'id': 'existing-$index',
        'category': categories[index],
        'name': 'Entreprise $index',
        'created_at_ms': now,
      });
    }

    final dao = await createDao();
    expect(
      await dao.create('Holding sans slot'),
      HoldingActionResult.noSlotAvailable,
    );
    expect(await db.query('holding_state'), isEmpty);
    expect(await db.query('business_companies'), hasLength(3));
  });

  test('le renommage met à jour le nom de l’entreprise Business', () async {
    final dao = await createDao();
    expect(await dao.create('Nom initial'), HoldingActionResult.success);

    expect(await dao.rename('Nom renommé'), HoldingActionResult.success);

    final company = (await db.query(
      'business_companies',
      where: 'category = ?',
      whereArgs: ['holding'],
    )).single;
    expect(company['name'], 'Nom renommé');
    expect((await db.query('holding_state')).single['name'], 'Nom renommé');
  });

  test(
    'acquiert les 40 titres sur 720 minutes, enchaîne les paliers et clôture',
    () async {
      final dao = await createDao();
      final initialTime = now;
      expect(await dao.create('Test Holding'), HoldingActionResult.success);

      now = initialTime + HoldingConfig.stageDurationMs(0);
      var snapshot = await dao.read();
      expect(snapshot.currentStage, 1);
      expect(snapshot.sealedTargetCount, 40);
      for (final target in snapshot.targets) {
        final rows = await db.query(
          'stock_positions',
          columns: const ['quantity'],
          where: 'ticker = ?',
          whereArgs: [target.ticker],
        );
        expect(rows.single['quantity'], target.floatShares);
      }

      for (final duration in HoldingConfig.stageDurationsMinutes.skip(1)) {
        now += duration * 60 * 1000;
        snapshot = await dao.read();
      }
      expect(snapshot.currentStage, 5);
      expect(snapshot.status, 'active');
      expect(snapshot.stageEndsAtMs, isNull);

      final businessBefore = await _accountBalance(
        db,
        DatabaseConstants.accountBusiness,
      );
      final stocksBefore = await _accountBalance(
        db,
        DatabaseConstants.accountStocks,
      );
      final treasury = snapshot.cashMinor;
      final unusedReserve = snapshot.reserveMinor;
      expect(await dao.close(), HoldingActionResult.success);
      final businessAfter = await _accountBalance(
        db,
        DatabaseConstants.accountBusiness,
      );
      expect(businessAfter - businessBefore, treasury);
      expect(
        await _accountBalance(db, DatabaseConstants.accountStocks),
        stocksBefore + unusedReserve,
      );
      expect(await db.query('holding_sealed_positions'), isEmpty);
      expect(
        await db.query(
          'business_companies',
          where: 'category = ?',
          whereArgs: ['holding'],
        ),
        isEmpty,
      );
      expect(
        (await BusinessRepository(
          databaseProvider: () async => db,
        ).read()).slotsUsed,
        0,
      );
      expect(await db.query('stock_positions'), hasLength(40));
      expect((await dao.read()).status, 'cloturee');
      await expectLater(
        db.update('holding_ledger', {'note': 'mutated'}),
        throwsA(anything),
      );
    },
  );

  test(
    'met le palier 0 en pause sans solde négatif puis reprend après complément',
    () async {
      final dao = await createDao();
      expect(await dao.create('Test Holding'), HoldingActionResult.success);
      final initial = HoldingRules.topTargets([
        for (final stock in catalog)
          HoldingCompanyShare(
            ticker: stock.ticker,
            totalShares: stock.totalShares,
            floatShares: stock.floatShares,
            currentPriceMinor: stock.initialPriceMinor,
            ownedShares: HoldingRules.minRequiredShares(stock.floatShares),
            dividendYieldBps: stock.dividendYieldBps,
          ),
      ]);
      final firstTicker = initial.first.ticker;
      final stock = catalog.firstWhere((item) => item.ticker == firstTicker);
      await db.update(
        'market_state',
        {'price_minor': stock.initialPriceMinor * 1000},
        where: 'ticker = ?',
        whereArgs: [firstTicker],
      );
      now += 18 * 60 * 1000;
      var snapshot = await dao.read();
      expect(snapshot.status, 'en_pause');
      expect(snapshot.missingForResumeMinor, greaterThan(BigInt.zero));
      expect(snapshot.pauseTicker, firstTicker);
      expect(snapshot.pausePriceMinor, stock.initialPriceMinor * 1000);
      expect(
        await _accountBalance(db, DatabaseConstants.accountStocks),
        greaterThanOrEqualTo(0),
      );

      final missing = snapshot.missingForResumeMinor.toInt();
      await db.rawUpdate(
        'UPDATE bank_accounts SET balance_minor = balance_minor + ? WHERE id = ?',
        [missing, DatabaseConstants.accountStocks],
      );
      expect(await dao.resume(), HoldingActionResult.success);
      snapshot = await dao.read();
      expect(snapshot.status, 'en_cours');
      expect(snapshot.sealedTargetCount, 1);
      expect(
        (await db.query(
          'holding_targets',
          columns: const ['status'],
          where: 'ticker = ?',
          whereArgs: [firstTicker],
        )).single['status'],
        'scelle',
      );
    },
  );

  test('clôture palier 0 restitue la réserve au Compte Titres', () async {
    final dao = await createDao();
    expect(await dao.create('Test Holding'), HoldingActionResult.success);
    final snapshot = await dao.read();
    final stockBefore = await _accountBalance(
      db,
      DatabaseConstants.accountStocks,
    );
    final businessBefore = await _accountBalance(
      db,
      DatabaseConstants.accountBusiness,
    );
    final positionsBefore = await db.query(
      'stock_positions',
      orderBy: 'ticker',
    );

    expect(await dao.close(), HoldingActionResult.success);

    expect(
      await _accountBalance(db, DatabaseConstants.accountStocks),
      stockBefore + snapshot.reserveMinor,
    );
    expect(
      await _accountBalance(db, DatabaseConstants.accountBusiness),
      businessBefore + snapshot.cashMinor,
    );
    expect(
      await db.query('stock_positions', orderBy: 'ticker'),
      positionsBefore,
    );
  });

  test('création et clôture conservent exactement la valeur détenue', () async {
    final dao = await createDao();
    final before = await _accountsAndPositionsValue(db);

    expect(await dao.create('Test Holding'), HoldingActionResult.success);
    final snapshot = await dao.read();
    final afterCreate =
        await _accountsAndPositionsValue(db) +
        BigInt.from(snapshot.cashMinor) +
        BigInt.from(snapshot.reserveMinor);
    expect(afterCreate, before);

    expect(await dao.close(), HoldingActionResult.success);
    expect(await _accountsAndPositionsValue(db), before);
  });

  test(
    'clôture palier 1 restitue toujours la réserve au Compte Titres',
    () async {
      final dao = await createDao();
      expect(await dao.create('Test Holding'), HoldingActionResult.success);
      now += HoldingConfig.stageDurationMs(0);
      final snapshot = await dao.read();
      expect(snapshot.currentStage, 1);
      expect(snapshot.reserveMinor, greaterThan(0));
      final stockBefore = await _accountBalance(
        db,
        DatabaseConstants.accountStocks,
      );

      expect(await dao.close(), HoldingActionResult.success);

      expect(
        await _accountBalance(db, DatabaseConstants.accountStocks),
        stockBefore + snapshot.reserveMinor,
      );
    },
  );

  test('scelle une cible détenue à 100 % et annule son stop ouvert', () async {
    final firstTarget = HoldingRules.topTargets([
      for (final stock in catalog)
        HoldingCompanyShare(
          ticker: stock.ticker,
          totalShares: stock.totalShares,
          floatShares: stock.floatShares,
          currentPriceMinor: stock.initialPriceMinor,
          ownedShares: HoldingRules.minRequiredShares(stock.floatShares),
          dividendYieldBps: stock.dividendYieldBps,
        ),
    ]).first;
    await db.update(
      'stock_positions',
      {'quantity': firstTarget.floatShares},
      where: 'ticker = ?',
      whereArgs: [firstTarget.ticker],
    );
    await db.update(
      'market_state',
      {'available_shares': 0},
      where: 'ticker = ?',
      whereArgs: [firstTarget.ticker],
    );
    await db.insert('stock_orders', {
      'ticker': firstTarget.ticker,
      'side': 'sell',
      'order_type': 'stop_loss',
      'tif': 'GTC',
      'status': 'pending',
      'qty_total': 1,
      'qty_filled': 0,
      'limit_price_minor': null,
      'stop_price_minor': firstTarget.currentPriceMinor - 1,
      'reserved_cash_minor': 0,
      'reserved_shares': 1,
      'filled_gross_minor': 0,
      'filled_fees_minor': 0,
      'created_tick': 0,
      'expires_tick': null,
      'updated_at_ms': now,
      'fail_reason': null,
    });
    final dao = await createDao();
    expect(await dao.create('Test Holding'), HoldingActionResult.success);
    now += 18 * 60 * 1000;

    final snapshot = await dao.read();
    final order = (await db.query('stock_orders')).single;
    final market = (await db.query(
      'market_state',
      columns: const ['available_shares'],
      where: 'ticker = ?',
      whereArgs: [firstTarget.ticker],
    )).single;

    expect(snapshot.sealedTargetCount, 1);
    expect(order['status'], 'cancelled');
    expect(order['fail_reason'], 'sealed_by_holding');
    expect(order['reserved_shares'], 0);
    expect(market['available_shares'], 0);
  });

  test('pause et journalise proprement un cours Bourse absent', () async {
    final dao = await createDao();
    expect(await dao.create('Test Holding'), HoldingActionResult.success);
    final ticker =
        (await db.query(
              'holding_targets',
              columns: const ['ticker'],
              orderBy: 'rank',
              limit: 1,
            )).single['ticker']!
            as String;
    await db.delete('market_state', where: 'ticker = ?', whereArgs: [ticker]);

    now += 18 * 60 * 1000;
    final snapshot = await dao.read();
    final state = (await db.query('holding_state')).single;
    final ledger = (await db.query(
      'holding_ledger',
      where: "event_type = 'acquisition_paused'",
    )).single;

    expect(state['status'], 'en_pause');
    expect(snapshot.pauseTicker, ticker);
    expect(snapshot.pausePriceMinor, isNull);
    expect(ledger['ticker'], ticker);
    expect(ledger['note'], contains('Cours indisponible'));
    expect(
      (await db.query(
        'holding_targets',
        where: 'ticker = ?',
        whereArgs: [ticker],
      )).single['status'],
      'en_attente',
    );
  });

  test(
    'pause sans rollback si le flottant disponible est insuffisant',
    () async {
      final dao = await createDao();
      expect(await dao.create('Test Holding'), HoldingActionResult.success);
      final ticker =
          (await db.query(
                'holding_targets',
                columns: const ['ticker'],
                orderBy: 'rank',
                limit: 1,
              )).single['ticker']!
              as String;
      await db.update(
        'market_state',
        {'available_shares': 0},
        where: 'ticker = ?',
        whereArgs: [ticker],
      );

      now += 18 * 60 * 1000;
      final snapshot = await dao.read();
      final triggeredPrice = snapshot.pausePriceMinor;
      await db.rawUpdate(
        'UPDATE market_state SET price_minor = price_minor + 1 WHERE ticker = ?',
        [ticker],
      );
      final afterPriceChange = await dao.read();
      final state = (await db.query('holding_state')).single;
      final ledger = (await db.query(
        'holding_ledger',
        where: "event_type = 'acquisition_paused'",
      )).single;

      expect(state['status'], 'en_pause');
      expect(snapshot.pauseTicker, ticker);
      expect(snapshot.pausePriceMinor, greaterThan(0));
      expect(afterPriceChange.pausePriceMinor, triggeredPrice);
      expect(ledger['note'], contains('manquantes'));
      expect(ledger['note'], contains('disponibles'));
      expect(
        await db.query(
          'stock_positions',
          where: 'ticker = ?',
          whereArgs: [ticker],
        ),
        isNotEmpty,
      );
    },
  );

  test(
    'respecte les 12 h même lorsque les 40 cibles sont déjà scellées',
    () async {
      final dao = await createDao();
      expect(await dao.create('Test Holding'), HoldingActionResult.success);
      final targets = await db.query('holding_targets');
      for (final target in targets) {
        final ticker = target['ticker']! as String;
        await db.update(
          'holding_targets',
          {'status': 'scelle', 'sealed_at_ms': now},
          where: 'ticker = ?',
          whereArgs: [ticker],
        );
        await db.insert('holding_sealed_positions', {
          'ticker': ticker,
          'sealed_at_ms': now,
        });
      }

      final ends =
          (await db.query(
                'holding_state',
                columns: const ['stage_ends_at_ms'],
              )).single['stage_ends_at_ms']!
              as int;
      now = ends - 1;
      var snapshot = await dao.read();
      expect(snapshot.currentStage, 0);
      expect(snapshot.status, 'en_cours');
      expect(snapshot.stageEndsAtMs, ends);

      now = ends;
      snapshot = await dao.read();

      expect(snapshot.currentStage, 1);
      expect(snapshot.stageStartedAtMs, ends);
      expect(snapshot.sealedTargetCount, HoldingConfig.topCount);
    },
  );

  test('réconcilie et journalise une divergence de scellement', () async {
    final dao = await createDao();
    expect(await dao.create('Test Holding'), HoldingActionResult.success);
    final targets = await db.query(
      'holding_targets',
      columns: const ['ticker'],
      orderBy: 'rank',
      limit: 2,
    );
    final missingSealTicker = targets[0]['ticker']! as String;
    final missingTargetTicker = targets[1]['ticker']! as String;
    await db.update(
      'holding_targets',
      {'status': 'scelle', 'sealed_at_ms': now},
      where: 'ticker = ?',
      whereArgs: [missingSealTicker],
    );
    await db.insert('holding_sealed_positions', {
      'ticker': missingTargetTicker,
      'sealed_at_ms': now,
    });

    final snapshot = await dao.read();
    for (final ticker in [missingSealTicker, missingTargetTicker]) {
      final sealRows = await db.query(
        'holding_sealed_positions',
        where: 'ticker = ?',
        whereArgs: [ticker],
      );
      final targetRow = (await db.query(
        'holding_targets',
        columns: const ['status', 'sealed_at_ms'],
        where: 'ticker = ?',
        whereArgs: [ticker],
      )).single;
      final repairRows = await db.query(
        'holding_ledger',
        where: "event_type = 'seal_state_reconciled' AND ticker = ?",
        whereArgs: [ticker],
      );

      expect(
        snapshot.targets.firstWhere((target) => target.ticker == ticker).sealed,
        isTrue,
      );
      expect(sealRows, hasLength(1));
      expect(targetRow['status'], 'scelle');
      expect(targetRow['sealed_at_ms'], now);
      expect(repairRows, hasLength(1));
    }
  });

  test('refuse un nom vide ou trop long sans créer la Holding', () async {
    final dao = await createDao();
    expect(await dao.create('   '), HoldingActionResult.invalidName);
    expect(
      await dao.create(List.filled(41, 'H').join()),
      HoldingActionResult.invalidName,
    );
    expect(await db.query('holding_state'), isEmpty);
  });
}

Future<int> _accountBalance(Database db, String accountId) async {
  final rows = await db.query(
    'bank_accounts',
    columns: const ['balance_minor'],
    where: 'id = ?',
    whereArgs: [accountId],
  );
  return rows.single['balance_minor']! as int;
}

Future<BigInt> _accountsAndPositionsValue(Database db) async {
  final accounts = await db.query(
    'bank_accounts',
    columns: const ['balance_minor'],
    where: 'id IN (?, ?)',
    whereArgs: [
      DatabaseConstants.accountStocks,
      DatabaseConstants.accountBusiness,
    ],
  );
  final positions = await db.query('stock_positions');
  final prices = {
    for (final row in await db.query(
      'market_state',
      columns: const ['ticker', 'price_minor'],
    ))
      row['ticker']! as String: row['price_minor']! as int,
  };
  return accounts.fold(
        BigInt.zero,
        (total, row) => total + BigInt.from(row['balance_minor']! as int),
      ) +
      positions.fold(
        BigInt.zero,
        (total, row) =>
            total +
            BigInt.from(row['quantity']! as int) *
                BigInt.from(prices[row['ticker']! as String]!),
      );
}
