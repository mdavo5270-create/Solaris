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
import 'package:solaris/features/investissement/bourse/catalog/stock_definition.dart';
import 'package:solaris/features/investissement/crypto/catalog/crypto_definition.dart';
import 'package:solaris/features/investissement/immobilier/catalog/property_definition.dart';
import 'package:solaris/features/patrimoine/data/models/patrimoine_models.dart';
import 'package:solaris/features/business/construction/data/models/construction_models.dart';
import 'package:solaris/features/profil/data/models/profil_models.dart';
import 'package:solaris/features/profil/data/profil_repository.dart';
import 'package:solaris/features/profil/rules/net_worth_rules.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;

void main() {
  late Database db;
  late ProfilRepository repository;

  final catalog = ProfilCatalog(
    stocks: const [
      StockDefinition(
        ticker: 'AAA',
        name: 'Acme',
        sector: 'Tech',
        initialPriceMinor: 100,
        totalShares: 10,
        floatShares: 10,
        dividendYieldBps: 0,
        betaBps: 0,
        volatility: MarketVolatility.low,
        growth: false,
      ),
    ],
    cryptos: const CryptoCatalog(
      assets: [
        CryptoAsset(
          symbol: 'BTC',
          name: 'Bitcoin',
          type: CryptoType.coin,
          priceMinor: 200,
          decimals: 0,
          lotSize: 1,
          availableUnits: 100,
          circulatingSupply: 100,
          volatilityBps: 0,
          stable: false,
        ),
      ],
      collectibles: [
        CryptoCollectible(
          id: 'nft-1',
          kind: CollectibleKind.nft,
          name: 'NFT One',
          collection: 'Test',
          priceCurrency: 'BTC',
          priceUnits: 2,
        ),
      ],
    ),
    properties: const [
      PropertyDefinition(
        id: 'home-1',
        rank: 1,
        tier: 1,
        name: 'Maison',
        district: 'Centre',
        city: 'Solaris',
        priceMinor: 100000,
        bedrooms: 2,
        bathrooms: 1,
        areaM2: 80,
      ),
    ],
    patrimoine: const [
      CatalogItem(
        id: 'car-1',
        name: 'Voiture',
        brand: 'Test',
        category: PatrimoineCategory.voiture,
        tier: 'base',
        rarity: 'rare',
        priceCents: 40000,
        rating: 1,
      ),
      CatalogItem(
        id: 'stamp-1',
        name: 'Timbre',
        brand: 'Test',
        category: PatrimoineCategory.timbre,
        tier: 'base',
        rarity: 'rare',
        priceCents: 10000,
        rating: 1,
      ),
    ],
    construction: const ConstructionCatalog(
      unitPricesLira: {
        ConstructionResource.builders: 500,
        ConstructionResource.metal: 100,
        ConstructionResource.wood: 50,
        ConstructionResource.concrete: 40,
      },
      creationCostLira: 450000,
      renameCostLira: 250,
      closureRefundBps: 3000,
      buildings: [],
    ),
  );

  setUpAll(() {
    ffi.sqfliteFfiInit();
    databaseFactory = ffi.databaseFactoryFfi;
  });

  setUp(() async {
    db = await databaseFactory.openDatabase(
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
      for (final statement in migration) {
        await db.execute(statement);
      }
    }
    await InitialData.seedIfNeeded(db);
    for (final (id, balance) in [
      (DatabaseConstants.accountChecking, 100),
      (DatabaseConstants.accountStocks, 200),
      (DatabaseConstants.accountImmobilier, 300),
      (DatabaseConstants.accountCrypto, 400),
      (DatabaseConstants.accountBusiness, 500),
    ]) {
      await db.update(
        'bank_accounts',
        {'balance_minor': balance},
        where: 'id = ?',
        whereArgs: [id],
      );
    }

    await db.insert('market_state', {
      'ticker': 'AAA',
      'price_minor': 100,
      'tick': 0,
      'seed': 1,
      'updated_at': 0,
      'available_shares': 8,
      'float_shares': 10,
    });
    await db.insert('stock_positions', {
      'ticker': 'AAA',
      'quantity': 2,
      'average_cost_minor': 100,
    });
    await db.insert('stock_ledger', {
      'ticker': 'AAA',
      'quantity': 10,
      'price_minor': 100,
      'fees_minor': 0,
      'side': 'buy',
      'created_at': 1,
    });
    await db.insert('stock_ledger', {
      'ticker': 'AAA',
      'quantity': 8,
      'price_minor': 120,
      'fees_minor': 0,
      'side': 'sell',
      'created_at': 2,
    });
    await db.insert('stock_orders', {
      'ticker': 'AAA',
      'side': 'buy',
      'order_type': 'limit',
      'tif': 'GTC',
      'status': 'pending',
      'qty_total': 1,
      'qty_filled': 0,
      'reserved_cash_minor': 500,
      'reserved_shares': 0,
      'filled_gross_minor': 0,
      'filled_fees_minor': 0,
      'created_tick': 0,
      'updated_at_ms': 1,
    });
    await db.insert('stock_dividend_ledger', {
      'ticker': 'AAA',
      'amount_minor': 70,
      'created_at': 3,
      'tick': 1,
    });

    await db.insert('property_catalog', {
      'id': 'home-1',
      'rank': 1,
      'tier': 1,
      'name': 'Maison',
      'district': 'Centre',
      'city': 'Solaris',
      'price_minor': 100000,
    });
    await db.insert('owned_properties', {
      'property_id': 'home-1',
      'purchase_price_minor': 100000,
      'purchased_at': 1,
      'rent_anchor_at': 1,
    });
    await db.insert('property_upgrades', {
      'property_id': 'home-1',
      'upgrade_id': 'paint',
      'cost_minor': 2000,
      'done_at': 2,
    });
    await db.insert('property_ledger', {
      'property_id': 'home-1',
      'kind': 'buy',
      'amount_minor': 100000,
      'created_at': 1,
    });
    await db.insert('property_ledger', {
      'property_id': 'home-1',
      'kind': 'upgrade',
      'amount_minor': 2000,
      'created_at': 2,
    });
    await db.insert('property_ledger', {
      'property_id': 'home-1',
      'kind': 'sell',
      'amount_minor': 121000,
      'created_at': 3,
    });
    await db.insert('rent_ledger', {
      'property_id': 'home-1',
      'periods': 1,
      'rent_per_period_minor': 80,
      'amount_minor': 80,
      'paid_at': 3,
    });

    await db.insert('crypto_market_state', {
      'symbol': 'BTC',
      'seed': 1,
      'hour': 1,
      'hour_open_minor': 300,
      'step': 1,
      'price_minor': 300,
      'available_units': 100,
    });
    await db.insert('crypto_positions', {
      'symbol': 'BTC',
      'units': 1,
      'cost_minor': 200,
    });
    await db.insert('crypto_collectibles', {
      'id': 'nft-1',
      'kind': 'nft',
      'price_minor': 600,
      'acquired_at': 1,
    });
    await db.insert('crypto_ledger', {
      'kind': 'buy',
      'ref': 'BTC',
      'units': 10,
      'price_minor': 100,
      'fees_minor': 0,
      'total_minor': 1000,
      'created_at': 1,
    });
    await db.insert('crypto_ledger', {
      'kind': 'sell',
      'ref': 'BTC',
      'units': 2,
      'price_minor': 150,
      'fees_minor': 0,
      'total_minor': 300,
      'created_at': 2,
    });

    await db.insert('patrimoine_owned_items', {
      'id': 'owned-car',
      'item_id': 'car-1',
      'category': 'voiture',
      'kind': 'vehicle',
      'purchase_price_cents': 40000,
      'purchased_at': 1,
    });
    await db.insert('patrimoine_owned_items', {
      'id': 'owned-stamp',
      'item_id': 'stamp-1',
      'category': 'timbre',
      'kind': 'collection',
      'purchase_price_cents': 10000,
      'purchased_at': 2,
    });
    await db.insert('patrimoine_ledger', {
      'id': 'buy-car',
      'item_id': 'car-1',
      'owned_item_id': 'owned-car',
      'event_type': 'BUY',
      'amount_cents': 40000,
      'balance_after_cents': 0,
      'created_at': 1,
    });
    await db.insert('patrimoine_ledger', {
      'id': 'sell-car',
      'item_id': 'car-1',
      'owned_item_id': 'owned-car',
      'event_type': 'SELL',
      'amount_cents': 30000,
      'balance_after_cents': 0,
      'created_at': 2,
    });
    repository = ProfilRepository(
      databaseProvider: () async => db,
      catalogProvider: () async => catalog,
    );
  });

  tearDown(() => db.close());

  test(
    'reads current values and reconstructs journal gains without writes',
    () async {
      final before = await db.rawQuery('SELECT total_changes() AS total');
      final snapshot = await repository.read();
      final after = await db.rawQuery('SELECT total_changes() AS total');

      expect(snapshot.playerName, 'Joueur');
      expect(
        NetWorthRules.liquidities(snapshot.netWorthLines),
        BigInt.from(1500),
      );
      expect(NetWorthRules.total(snapshot.netWorthLines), BigInt.from(144600));
      final fortuneCategories = NetWorthRules.categories(
        snapshot.netWorthLines,
      );
      expect(
        fortuneCategories.fold(
          BigInt.zero,
          (total, value) => total + value.amountMinor,
        ),
        BigInt.from(144600),
      );
      expect(
        fortuneCategories
            .singleWhere(
              (value) => value.category == ProfilFortuneCategory.linkedAccounts,
            )
            .amountMinor,
        BigInt.from(1400),
      );
      expect(
        snapshot.netWorthLines
            .singleWhere(
              (line) => line.label == 'Fonds réservés (ordres Bourse)',
            )
            .amountMinor,
        BigInt.from(500),
      );
      expect(
        snapshot.statistics
            .singleWhere((item) => item.label == 'Emplacements')
            .owned,
        0,
      );
      expect(
        snapshot.netWorthLines
            .singleWhere((line) => line.label == 'Maison')
            .amountMinor,
        BigInt.from(103000),
      );
      expect(
        snapshot.statistics
            .singleWhere((item) => item.label == 'Cryptos')
            .owned,
        1,
      );
      expect(
        snapshot.statistics.singleWhere((item) => item.label == 'NFT').owned,
        1,
      );
      expect(snapshot.gains.map((gain) => gain.amountMinor), [
        BigInt.zero,
        BigInt.from(80),
        BigInt.from(70),
        BigInt.from(160),
        BigInt.from(100),
        BigInt.from(19000),
        BigInt.from(-10000),
        BigInt.zero,
      ]);
      expect(after.single['total'], before.single['total']);
    },
  );

  test(
    'fortune Construction reste inchangée après achat et lancement',
    () async {
      await db.update(
        'bank_accounts',
        {'balance_minor': 1000000},
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountBusiness],
      );
      final before = await repository.read();
      await db.update(
        'construction_inventory',
        {'quantity': 1},
        where: 'resource_id = ?',
        whereArgs: ['builders'],
      );
      await db.update(
        'bank_accounts',
        {'balance_minor': 950000},
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountBusiness],
      );
      await db.insert('construction_jobs', {
        'building_id': 'b01',
        'started_at_ms': 1,
        'ends_at_ms': 3600001,
        'cost_minor': 500000,
        'sale_minor': 600000,
        'profit_minor': 100000,
        'status': 'building',
      });
      await db.update(
        'bank_accounts',
        {'balance_minor': 450000},
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountBusiness],
      );

      final after = await repository.read();
      expect(after.totalFortuneMinor, before.totalFortuneMinor);
    },
  );

  test(
    'les gains Affaires utilisent les ventes Construction conservées',
    () async {
      await db.insert('construction_jobs', {
        'building_id': 'b01',
        'started_at_ms': 1,
        'ends_at_ms': 3600001,
        'cost_minor': 500000,
        'sale_minor': 600000,
        'profit_minor': 100000,
        'status': 'sold',
      });

      final snapshot = await repository.read();
      expect(
        snapshot.gains
            .singleWhere((gain) => gain.label == 'Affaires')
            .amountMinor,
        BigInt.from(100000),
      );
    },
  );

  test(
    'la position scellée rejoint Holding sans double compter les actions',
    () async {
      await db.insert('holding_state', {
        'id': 1,
        'name': 'Solaris',
        'current_stage': 5,
        'status': 'active',
        'stage_started_at_ms': 1,
        'stage_ends_at_ms': null,
        'pause_started_at_ms': null,
        'reserved_budget_minor': 0,
        'remaining_reserve_minor': 50,
        'cash_minor': 25,
        'realized_gains_minor': 0,
        'realized_losses_minor': 0,
        'fees_minor': 0,
        'dividends_total_minor': 0,
        'acquisition_cost_minor': 0,
        'created_at_ms': 1,
        'updated_at_ms': 1,
      });
      await db.insert('holding_sealed_positions', {
        'ticker': 'AAA',
        'sealed_at_ms': 1,
      });

      final snapshot = await repository.read();
      expect(
        snapshot.netWorthLines.where((line) => line.label == 'Acme (AAA)'),
        isEmpty,
      );
      expect(
        snapshot.netWorthLines
            .singleWhere((line) => line.label == 'Société Holding')
            .amountMinor,
        BigInt.from(275),
      );
      expect(NetWorthRules.total(snapshot.netWorthLines), BigInt.from(144675));
    },
  );
}
