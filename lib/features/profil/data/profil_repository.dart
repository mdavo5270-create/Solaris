import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_constants.dart';
import '../../investissement/bourse/catalog/stocks_catalog_loader.dart';
import '../../investissement/crypto/catalog/crypto_catalog_loader.dart';
import '../../investissement/crypto/rules/portfolio/crypto_position_calculator.dart';
import '../../investissement/immobilier/catalog/property_catalog.dart';
import '../../investissement/immobilier/rules/upgrade_rules.dart';
import '../../patrimoine/data/patrimoine_catalog_loader.dart';
import '../../patrimoine/data/models/patrimoine_models.dart';
import '../../patrimoine/rules/patrimoine_rules.dart';
import '../../business/construction/data/construction_catalog_loader.dart';
import '../../business/construction/data/models/construction_models.dart';
import '../data/models/profil_models.dart';
import '../rules/stats_rules.dart';

abstract interface class ProfilStore {
  Future<ProfilSnapshot> read();
}

class ProfilRepository implements ProfilStore {
  ProfilRepository({
    Future<Database> Function()? databaseProvider,
    Future<ProfilCatalog> Function()? catalogProvider,
  }) : _databaseProvider = databaseProvider ?? (() => AppDatabase.instance),
       _catalogProvider = catalogProvider ?? _loadCatalog;

  final Future<Database> Function() _databaseProvider;
  final Future<ProfilCatalog> Function() _catalogProvider;
  Future<ProfilCatalog>? _catalog;

  static Future<ProfilCatalog> _loadCatalog() async {
    final stocks = await const StocksCatalogLoader().load();
    final cryptos = await const CryptoCatalogLoader().load();
    final properties = parsePropertyCatalog(
      await rootBundle.loadString('assets/catalogs/properties.json'),
    );
    final patrimoine = await PatrimoineCatalogLoader().load();
    final construction = await const ConstructionCatalogLoader().load();
    return ProfilCatalog(
      stocks: stocks,
      cryptos: cryptos,
      properties: properties,
      patrimoine: patrimoine,
      construction: construction,
    );
  }

  Future<ProfilCatalog> get _catalogData => _catalog ??= _catalogProvider();

  @override
  Future<ProfilSnapshot> read() async {
    final catalog = await _catalogData;
    final db = await _databaseProvider();
    return db.transaction((txn) => _read(txn, catalog));
  }

  Future<ProfilSnapshot> _read(
    DatabaseExecutor db,
    ProfilCatalog catalog,
  ) async {
    final accountRows = await db.query('bank_accounts');
    final accounts = <String, BigInt>{
      for (final row in accountRows)
        row['id']! as String: BigInt.from(row['balance_minor']! as int),
    };
    BigInt account(String id) {
      final value = accounts[id];
      if (value == null) throw StateError('Compte bancaire absent : $id');
      return value;
    }

    final profileRows = await db.query(
      'game_profile',
      columns: const ['player_name'],
      where: 'id = 1',
    );
    if (profileRows.isEmpty) throw StateError('Profil joueur absent.');

    final netWorth = <ProfilValueLine>[
      ProfilValueLine(
        section: 'A. Compte courant',
        label: 'Compte courant',
        amountMinor: account(DatabaseConstants.accountChecking),
        category: ProfilFortuneCategory.balance,
        isCash: true,
      ),
      for (final (id, label) in [
        (DatabaseConstants.accountStocks, 'Compte Titres'),
        (DatabaseConstants.accountImmobilier, 'Compte Immobilier'),
        (DatabaseConstants.accountCrypto, 'Compte Crypto'),
        (DatabaseConstants.accountBusiness, 'Compte Business'),
      ])
        ProfilValueLine(
          section: 'B. Autres comptes',
          label: label,
          amountMinor: account(id),
          category: ProfilFortuneCategory.linkedAccounts,
          isCash: true,
        ),
    ];

    final stockRows = await db.query('stock_positions');
    final sealedStockRows = await db.query('holding_sealed_positions');
    final sealedStockTickers = sealedStockRows
        .map((row) => row['ticker']! as String)
        .toSet();
    final stockMarket = {
      for (final row in await db.query(
        'market_state',
        columns: const ['ticker', 'price_minor'],
      ))
        row['ticker']! as String: row['price_minor']! as int,
    };
    final stocksByTicker = {
      for (final stock in catalog.stocks) stock.ticker: stock,
    };
    final heldShares = <String, int>{};
    var personalStockCount = 0;
    for (final row in stockRows) {
      final ticker = row['ticker']! as String;
      final stock = stocksByTicker[ticker];
      if (stock == null) throw StateError('Action inconnue : $ticker');
      final quantity = row['quantity']! as int;
      if (quantity <= 0) continue;
      heldShares[ticker] = quantity;
      if (sealedStockTickers.contains(ticker)) continue;
      personalStockCount++;
      final price = stockMarket[ticker] ?? stock.initialPriceMinor;
      netWorth.add(
        ProfilValueLine(
          section: 'C. Actions',
          label: '${stock.name} (${stock.ticker})',
          amountMinor: BigInt.from(quantity) * BigInt.from(price),
          category: ProfilFortuneCategory.stocks,
        ),
      );
    }
    if (personalStockCount == 0) {
      netWorth.add(
        ProfilValueLine(
          section: 'C. Actions',
          label: 'Aucune action détenue',
          amountMinor: BigInt.zero,
          category: ProfilFortuneCategory.stocks,
        ),
      );
    }
    final reservedStockCashRows = await db.query(
      'stock_orders',
      columns: const ['reserved_cash_minor'],
      where: "status IN ('pending', 'partial') AND reserved_cash_minor > 0",
    );
    final reservedStockCash = reservedStockCashRows.fold(
      BigInt.zero,
      (total, row) => total + BigInt.from(row['reserved_cash_minor']! as int),
    );
    if (reservedStockCash > BigInt.zero) {
      netWorth.add(
        ProfilValueLine(
          section: 'C. Actions',
          label: 'Fonds réservés (ordres Bourse)',
          amountMinor: reservedStockCash,
          category: ProfilFortuneCategory.stocks,
        ),
      );
    }

    final propertiesById = {
      for (final property in catalog.properties) property.id: property,
    };
    final upgradesByProperty = <String, Set<UpgradeType>>{};
    for (final row in await db.query('property_upgrades')) {
      final type = UpgradeType.byId(row['upgrade_id']! as String);
      if (type == null) {
        throw StateError('Amélioration immobilière inconnue.');
      }
      upgradesByProperty
          .putIfAbsent(row['property_id']! as String, () => <UpgradeType>{})
          .add(type);
    }
    final ownedProperties = await db.query('owned_properties');
    for (final row in ownedProperties) {
      final id = row['property_id']! as String;
      final property = propertiesById[id];
      if (property == null) throw StateError('Bien immobilier inconnu : $id');
      final value = propertyValueBigInt(
        property.priceMinor,
        upgradesByProperty[id] ?? const <UpgradeType>{},
      );
      netWorth.add(
        ProfilValueLine(
          section: 'D. Immobilier',
          label: property.name,
          amountMinor: value,
          category: ProfilFortuneCategory.realEstate,
        ),
      );
    }
    if (ownedProperties.isEmpty) {
      netWorth.add(
        ProfilValueLine(
          section: 'D. Immobilier',
          label: 'Aucun bien immobilier détenu',
          amountMinor: BigInt.zero,
          category: ProfilFortuneCategory.realEstate,
        ),
      );
    }

    final cryptoMarket = {
      for (final row in await db.query('crypto_market_state'))
        row['symbol']! as String: row['price_minor']! as int,
    };
    final cryptoAssets = {
      for (final asset in catalog.cryptos.assets) asset.symbol: asset,
    };
    final cryptoCalculator = const CryptoPositionCalculator();
    final cryptoPositions = await db.query('crypto_positions');
    final ownedCryptoSymbols = <String>{};
    for (final row in cryptoPositions) {
      final symbol = row['symbol']! as String;
      final asset = cryptoAssets[symbol];
      if (asset == null) throw StateError('Crypto inconnue : $symbol');
      final units = row['units']! as int;
      if (units <= 0) continue;
      ownedCryptoSymbols.add(symbol);
      netWorth.add(
        ProfilValueLine(
          section: 'E. Crypto et NFT',
          label: asset.name,
          amountMinor: cryptoCalculator.valueBigInt(
            asset,
            units,
            cryptoMarket[symbol] ?? asset.priceMinor,
          ),
          category: ProfilFortuneCategory.cryptoAndNft,
        ),
      );
    }

    final collectibles = {
      for (final item in catalog.cryptos.collectibles) item.id: item,
    };
    final ownedNfts = (await db.query(
      'crypto_collectibles',
      where: "kind = 'nft'",
      columns: const ['id'],
    )).map((row) => row['id']! as String).toList(growable: false);
    for (final id in ownedNfts) {
      final nft = collectibles[id];
      if (nft == null || nft.priceCurrency == null || nft.priceUnits == null) {
        throw StateError('NFT inconnu ou sans prix courant : $id');
      }
      final asset = cryptoAssets[nft.priceCurrency];
      if (asset == null) {
        throw StateError('Crypto de cotation inconnue : ${nft.priceCurrency}');
      }
      netWorth.add(
        ProfilValueLine(
          section: 'E. Crypto et NFT',
          label: nft.name,
          amountMinor: cryptoCalculator.valueBigInt(
            asset,
            nft.priceUnits!,
            cryptoMarket[asset.symbol] ?? asset.priceMinor,
          ),
          category: ProfilFortuneCategory.cryptoAndNft,
        ),
      );
    }
    if (ownedCryptoSymbols.isEmpty && ownedNfts.isEmpty) {
      netWorth.add(
        ProfilValueLine(
          section: 'E. Crypto et NFT',
          label: 'Aucune crypto ni NFT détenu',
          amountMinor: BigInt.zero,
          category: ProfilFortuneCategory.cryptoAndNft,
        ),
      );
    }

    final patrimoineById = {
      for (final item in catalog.patrimoine) item.id: item,
    };
    final ownedPatrimoine = await db.query(
      'patrimoine_owned_items',
      where: 'sold_at IS NULL',
      orderBy: 'purchased_at ASC, id ASC',
    );
    final patrimoineCounts = <PatrimoineCategory, int>{};
    for (final row in ownedPatrimoine) {
      final id = row['item_id']! as String;
      final item = patrimoineById[id];
      if (item == null) throw StateError('Objet de patrimoine inconnu : $id');
      final category = PatrimoineCategory.fromKey(row['category']! as String);
      patrimoineCounts.update(
        category,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
      netWorth.add(
        ProfilValueLine(
          section: category.kind == PatrimoineKind.vehicle
              ? 'F. Transports'
              : 'G. Collections',
          label: item.name,
          amountMinor: PatrimoineRules.resaleValueBigInt(
            row['purchase_price_cents']! as int,
            category.kind,
          ),
          category: category.kind == PatrimoineKind.vehicle
              ? ProfilFortuneCategory.transport
              : ProfilFortuneCategory.collections,
        ),
      );
    }
    for (final (section, kind) in [
      ('F. Transports', PatrimoineKind.vehicle),
      ('G. Collections', PatrimoineKind.collection),
    ]) {
      if (!netWorth.any((line) => line.section == section)) {
        netWorth.add(
          ProfilValueLine(
            section: section,
            label: kind == PatrimoineKind.vehicle
                ? 'Aucun transport détenu'
                : 'Aucune collection détenue',
            amountMinor: BigInt.zero,
            category: kind == PatrimoineKind.vehicle
                ? ProfilFortuneCategory.transport
                : ProfilFortuneCategory.collections,
          ),
        );
      }
    }
    netWorth.add(
      ProfilValueLine(
        section: 'H. Entreprises',
        label: 'Société Holding',
        amountMinor: await _holdingValueMinor(db, stockMarket),
        category: ProfilFortuneCategory.business,
      ),
    );
    if (catalog.construction != null) {
      var constructionValue = BigInt.zero;
      final inventoryRows = await db.query('construction_inventory');
      for (final row in inventoryRows) {
        final resource = ConstructionResource.fromId(
          row['resource_id']! as String,
        );
        final quantity = row['quantity']! as int;
        constructionValue +=
            BigInt.from(quantity) *
            BigInt.from(catalog.construction!.unitPriceMinor(resource));
      }
      final activeJobs = await db.query(
        'construction_jobs',
        where: "status = 'building'",
      );
      for (final row in activeJobs) {
        constructionValue += BigInt.from(row['cost_minor']! as int);
      }
      netWorth.add(
        ProfilValueLine(
          section: 'H. Entreprises',
          label: 'Construction : ressources et chantiers',
          amountMinor: constructionValue,
          category: ProfilFortuneCategory.business,
        ),
      );
    }

    final stocksLedger = [
      for (final row in await db.query(
        'stock_ledger',
        orderBy: 'created_at ASC, id ASC',
      ))
        StockLedgerEntry(
          ticker: row['ticker']! as String,
          side: row['side']! as String,
          quantity: row['quantity']! as int,
          priceMinor: row['price_minor']! as int,
          feesMinor: row['fees_minor']! as int,
          creditedMinor: row['credited_minor'] as int?,
        ),
    ];
    final cryptoLedger = [
      for (final row in await db.query(
        'crypto_ledger',
        orderBy: 'created_at ASC, id ASC',
      ))
        CryptoLedgerEntry(
          kind: row['kind']! as String,
          symbol: row['ref'] as String? ?? '',
          units: row['units']! as int,
          totalMinor: row['total_minor']! as int,
        ),
    ];
    final propertyLedger = [
      for (final row in await db.query('property_ledger', orderBy: 'id ASC'))
        PropertyLedgerEntry(
          propertyId: row['property_id']! as String,
          kind: row['kind']! as String,
          amountMinor: row['amount_minor']! as int,
          creditedMinor: row['credited_minor'] as int?,
        ),
    ];
    final patrimoineLedger = [
      for (final row in await db.query(
        'patrimoine_ledger',
        orderBy: 'created_at ASC, id ASC',
      ))
        PatrimoineLedgerEntry(
          ownedItemId: row['owned_item_id']! as String,
          eventType: row['event_type']! as String,
          amountCents: row['amount_cents']! as int,
        ),
    ];
    final dividends = await db.query(
      'stock_dividend_ledger',
      columns: const ['amount_minor'],
    );
    final rents = await db.query(
      'rent_ledger',
      columns: const ['amount_minor'],
    );
    final constructionSoldJobs = await db.query(
      'construction_jobs',
      columns: const ['profit_minor'],
      where: "status = 'sold'",
    );
    final constructionGains = constructionSoldJobs.fold(
      BigInt.zero,
      (total, row) => total + BigInt.from(row['profit_minor']! as int),
    );
    BigInt sumAmounts(List<Map<String, Object?>> rows) => rows.fold(
      BigInt.zero,
      (total, row) => total + BigInt.from(row['amount_minor']! as int),
    );

    final propertyCounts = <PatrimoineCategory, int>{
      for (final category in PatrimoineCategory.values)
        category: patrimoineCounts[category] ?? 0,
    };
    final propertiesByCategory = <PatrimoineCategory, int>{
      for (final category in PatrimoineCategory.values)
        category: catalog.patrimoine
            .where((item) => item.category == category)
            .length,
    };
    final businessCompanyRows = await db.query(
      'business_companies',
      columns: const ['category'],
    );
    final businessCategories = {
      for (final row in businessCompanyRows) row['category']! as String,
    };
    final activeHolding = await db.query(
      'holding_state',
      columns: const ['status'],
      where: "id = 1 AND status != 'cloturee'",
      limit: 1,
    );
    final businessCompanyCount =
        businessCategories.length +
        (activeHolding.isNotEmpty && !businessCategories.contains('holding')
            ? 1
            : 0);
    final slotsOwned = await _businessSlotsOwned(db);
    final acquiredCompanies = heldShares.entries.where((entry) {
      final stock = stocksByTicker[entry.key]!;
      return StatsRules.companyIsBoughtOut(
        ownedShares: entry.value,
        existingShares: stock.floatShares,
      );
    }).length;
    final statistics = <ProfilStatistic>[
      ProfilStatistic(
        label: 'Entreprises',
        owned: businessCompanyCount,
        total: 0,
        group: ProfilStatisticGroup.possessions,
        showTotal: false,
      ),
      ProfilStatistic(
        label: 'Emplacements',
        owned: businessCompanyCount,
        total: slotsOwned,
        group: ProfilStatisticGroup.possessions,
      ),
      ProfilStatistic(
        label: 'Biens immobiliers',
        owned: ownedProperties.length,
        total: catalog.properties.length,
        group: ProfilStatisticGroup.possessions,
        completionLabel: ownedProperties.length == catalog.properties.length
            ? 'Tout acheté'
            : null,
      ),
      ProfilStatistic(
        label: 'Sociétés rachetées à 100 % des parts',
        owned: acquiredCompanies,
        total: catalog.stocks.length,
        group: ProfilStatisticGroup.possessions,
      ),
      ProfilStatistic(
        label: 'Sociétés avec actions',
        owned: heldShares.length,
        total: 0,
        group: ProfilStatisticGroup.possessions,
        showTotal: false,
      ),
      ProfilStatistic(
        label: 'Cryptos',
        owned: ownedCryptoSymbols.length,
        total: catalog.cryptos.assets.length,
        group: ProfilStatisticGroup.possessions,
      ),
      ProfilStatistic(
        label: 'NFT',
        owned: ownedNfts.length,
        total: 0,
        group: ProfilStatisticGroup.possessions,
        showTotal: false,
      ),
      for (final (category, label) in [
        (PatrimoineCategory.voiture, 'Voitures'),
        (PatrimoineCategory.aeronef, 'Aéronefs'),
        (PatrimoineCategory.yacht, 'Yachts'),
        (PatrimoineCategory.moto, 'Motos'),
        (PatrimoineCategory.piece, 'Pièces'),
        (PatrimoineCategory.peinture, 'Peintures'),
        (PatrimoineCategory.voitureRetro, 'Voitures rétro'),
        (PatrimoineCategory.objetUnique, 'Objets uniques'),
        (PatrimoineCategory.bijou, 'Bijoux'),
        (PatrimoineCategory.timbre, 'Timbres'),
      ])
        ProfilStatistic(
          label: label,
          owned: propertyCounts[category]!,
          total: propertiesByCategory[category]!,
          group: category.kind == PatrimoineKind.vehicle
              ? ProfilStatisticGroup.vehicles
              : ProfilStatisticGroup.collections,
          completionLabel:
              category.kind == PatrimoineKind.collection &&
                  propertiesByCategory[category]! > 0 &&
                  propertyCounts[category] == propertiesByCategory[category]
              ? 'Collection complète'
              : null,
        ),
    ];
    final gains = <ProfilGain>[
      ProfilGain(label: 'Affaires', amountMinor: constructionGains),
      ProfilGain(label: 'Loyers', amountMinor: sumAmounts(rents)),
      ProfilGain(label: 'Dividendes', amountMinor: sumAmounts(dividends)),
      ProfilGain(
        label: 'Trading bourse',
        amountMinor: StatsRules.realizedStockGains(stocksLedger),
      ),
      ProfilGain(
        label: 'Trading crypto',
        amountMinor: StatsRules.realizedCryptoGains(cryptoLedger),
      ),
      ProfilGain(
        label: 'Immobilier',
        amountMinor: StatsRules.realizedPropertyGains(propertyLedger),
      ),
      ProfilGain(
        label: 'Patrimoine',
        amountMinor: StatsRules.realizedPatrimoineGains(patrimoineLedger),
      ),
      ProfilGain(
        label: 'Ressources précieuses',
        amountMinor: BigInt.zero,
        currencySymbol: 'L',
        note: 'Bientôt disponible',
      ),
    ];
    final taxEvents = await db.query(
      'taxable_income_events',
      columns: const ['tax_due_minor'],
    );
    final taxAllocations = await db.query(
      'tax_payment_allocations',
      columns: const ['amount_minor'],
    );
    final taxPayments = await db.query(
      'tax_payments',
      columns: const ['amount_minor'],
    );
    final totalTaxDue = taxEvents.fold(
      BigInt.zero,
      (total, row) => total + BigInt.from(row['tax_due_minor']! as int),
    );
    final totalTaxAllocated = taxAllocations.fold(
      BigInt.zero,
      (total, row) => total + BigInt.from(row['amount_minor']! as int),
    );
    final totalTaxPaid = taxPayments.fold(
      BigInt.zero,
      (total, row) => total + BigInt.from(row['amount_minor']! as int),
    );
    return ProfilSnapshot(
      playerName: profileRows.single['player_name']! as String,
      netWorthLines: List.unmodifiable(netWorth),
      statistics: List.unmodifiable(statistics),
      gains: List.unmodifiable(gains),
      taxesPaidMinor: totalTaxPaid,
      taxesDueMinor: totalTaxDue - totalTaxAllocated,
    );
  }

  Future<int> _businessSlotsOwned(DatabaseExecutor db) async {
    final rows = await db.query(
      'business_state',
      columns: const ['slots_owned'],
      where: 'id = 1',
    );
    if (rows.isEmpty) {
      throw StateError('État des emplacements Business absent.');
    }
    return rows.single['slots_owned']! as int;
  }

  Future<BigInt> _holdingValueMinor(
    DatabaseExecutor db,
    Map<String, int> marketPrices,
  ) async {
    final states = await db.query(
      'holding_state',
      columns: const ['cash_minor', 'remaining_reserve_minor'],
      where: "id = 1 AND status != 'cloturee'",
      limit: 1,
    );
    if (states.isEmpty) return BigInt.zero;
    var value =
        BigInt.from(states.single['cash_minor']! as int) +
        BigInt.from(states.single['remaining_reserve_minor']! as int);
    final positions = await db.rawQuery(
      'SELECT sealed.ticker, positions.quantity '
      'FROM holding_sealed_positions AS sealed '
      'JOIN stock_positions AS positions ON positions.ticker = sealed.ticker',
    );
    for (final position in positions) {
      final ticker = position['ticker']! as String;
      final price = marketPrices[ticker];
      if (price == null) {
        throw StateError('Cours absent pour une position Holding : $ticker');
      }
      value += BigInt.from(position['quantity']! as int) * BigInt.from(price);
    }
    return value;
  }
}
