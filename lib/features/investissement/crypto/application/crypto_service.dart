import 'package:sqflite/sqflite.dart';

import '../../../../core/engine/account_balance_events.dart';
import '../../../../core/database/database_constants.dart';
import '../../../profil/taxes/application/tax_service.dart';
import '../../../profil/taxes/rules/tax_rules.dart';
import '../catalog/crypto_definition.dart';
import '../contracts/crypto_api.dart';
import '../contracts/crypto_repository.dart';
import '../data/crypto_dao.dart';
import '../data/tables/crypto_candles_table.dart';
import '../rules/execution/crypto_fees.dart';
import '../rules/execution/crypto_order_validator.dart';
import '../rules/execution/quote_lock.dart';
import '../rules/portfolio/crypto_position_calculator.dart';
import '../rules/pricing/crypto_candles_builder.dart';
import '../rules/pricing/crypto_price_engine.dart';

class CryptoService implements CryptoApi {
  CryptoService({
    required this.catalog,
    required CryptoRepository repository,
    DateTime Function()? clock,
    this.seed = 20261223,
    this.historyDays = 400,
  }) : _repository = repository,
       _clock = clock ?? DateTime.now;

  static const _hourlyKept = 31 * 24;
  static const _hourMs = 3600000;
  static const _minuteMs = 60000;
  static const _maxImpactBps = 250;

  @override
  final CryptoCatalog catalog;
  final CryptoRepository _repository;
  final DateTime Function() _clock;
  final int seed;
  final int historyDays;

  static const _calc = CryptoPositionCalculator();
  static const _fees = CryptoFees();
  static const _validator = CryptoOrderValidator();
  final _usedLocks = Expando<bool>();
  final Map<String, int> _consumedBuyBySymbol = {};
  final Map<String, int> _consumedSellBySymbol = {};
  String _periodKey = '';
  bool _clockRollback = false;

  @override
  DateTime now() => _clock();

  int get _ms => now().millisecondsSinceEpoch;

  /// Avance le marché jusqu'à l'instant présent (crée l'historique au
  /// premier lancement). Le résultat ne dépend pas de la fréquence d'appel.
  Future<void> sync() => _repository.transaction((dao) async {
    final hour = _ms ~/ _hourMs;
    final step = (_ms % _hourMs) ~/ _minuteMs + 1;
    final nextPeriod = '$hour:$step';
    if (_periodKey.isNotEmpty && _periodKey != nextPeriod) {
      _consumedBuyBySymbol.clear();
      _consumedSellBySymbol.clear();
    }
    _periodKey = nextPeriod;
    final market = await dao.market();
    final profileRows = await dao.db.query(
      'game_profile',
      columns: const ['world_seed'],
      where: 'id = 1',
      limit: 1,
    );
    final profileSeed = profileRows.isEmpty
        ? null
        : profileRows.single['world_seed'] as int?;
    final worldSeed = seed == 20261223 && profileSeed != null
        ? profileSeed
        : seed;
    if (await dao.catalogVersion() < 2) {
      final positions = await dao.positions();
      for (final asset in catalog.assets) {
        final row = market[asset.symbol];
        if (row == null) continue;
        final heldUnits = positions[asset.symbol]?.units ?? 0;
        final availableUnits = (asset.availableUnits - heldUnits)
            .clamp(0, asset.availableUnits)
            .toInt();
        await dao.setAvailable(asset.symbol, availableUnits);
        market[asset.symbol] = row.withAvailableUnits(availableUnits);
      }
      await dao.saveCatalogVersion(2);
    }
    final clockRollback = catalog.assets.any((asset) {
      final row = market[asset.symbol];
      return row != null &&
          (hour < row.hour || (hour == row.hour && step < row.step));
    });
    _clockRollback = clockRollback;
    if (clockRollback) return;

    final unchanged = catalog.assets.every((asset) {
      final row = market[asset.symbol];
      return row != null && row.hour == hour && row.step == step;
    });
    if (unchanged) return;

    final batchRows = <Map<String, Object>>[];

    for (final asset in catalog.assets) {
      final row = market[asset.symbol];
      if (row != null) {
        if (hour == row.hour && step == row.step) continue;
      }
      final engine = CryptoPriceEngine(row?.seed ?? worldSeed);
      var cursor = row?.hour ?? hour - historyDays * 24;
      var open = row?.hourOpenMinor ?? asset.priceMinor;
      final daily = <int, Candle>{};
      for (; cursor < hour; cursor++) {
        if (cursor % 24 == 0) await Future<void>.delayed(Duration.zero);
        // Old daily history only needs hourly closes; keep full intrahour
        // candles for the retained hourly window.
        final candle = engine.candle(
          asset,
          cursor,
          open,
          includeIntrahourDetails: cursor >= hour - _hourlyKept,
        );
        if (cursor >= hour - _hourlyKept) {
          batchRows.add(CryptoDao.candleMap(asset.symbol, 'h', candle));
        }
        final day = cursor ~/ 24;
        final previous = daily[day];
        daily[day] = previous == null
            ? candle.withBucket(day)
            : previous.merge(candle);
        open = candle.closeMinor;
      }
      if (daily.isNotEmpty) {
        final first = daily.keys.first;
        final stored = await dao.candles(asset.symbol, 'd', fromBucket: first);
        if (stored.isNotEmpty) daily[first] = stored.first.merge(daily[first]!);
        for (final candle in daily.values) {
          batchRows.add(CryptoDao.candleMap(asset.symbol, 'd', candle));
        }
      }
      await dao.saveMarket(
        MarketRow(
          symbol: asset.symbol,
          seed: engine.seed,
          hour: hour,
          hourOpenMinor: open,
          step: step,
          priceMinor: engine.candle(asset, hour, open, steps: step).closeMinor,
          availableUnits: row?.availableUnits ?? asset.availableUnits,
        ),
      );
    }

    // Un seul aller-retour : indispensable au premier lancement.
    final batch = dao.db.batch();
    for (final values in batchRows) {
      batch.insert(
        cryptoCandlesTable,
        values,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
    await dao.pruneHourly(hour - _hourlyKept);
  });

  @override
  Future<CryptoSnapshot> snapshot() async {
    await sync();
    final dao = await _repository.read();
    final market = await dao.market();
    final positions = await dao.positions();
    final favorites = await dao.favorites();
    final hour = market.isEmpty ? _ms ~/ _hourMs : market.values.first.hour;
    final previous = {
      for (final m in await dao.db.query(
        cryptoCandlesTable,
        where: "resolution = 'h' AND bucket = ?",
        whereArgs: [hour - 24],
      ))
        m['symbol']! as String: m['close_minor']! as int,
    };
    return CryptoSnapshot(
      checkingMinor: await dao.balance(DatabaseConstants.accountChecking),
      cryptoMinor: await dao.balance(DatabaseConstants.accountCrypto),
      owned: await dao.ownedCollectibles(),
      quotes: [
        for (final asset in catalog.assets)
          CryptoQuote(
            asset: asset,
            priceMinor: market[asset.symbol]!.priceMinor,
            previousMinor:
                previous[asset.symbol] ?? market[asset.symbol]!.priceMinor,
            availableUnits: market[asset.symbol]!.availableUnits,
            marketCapMinor: _calc.marketCap(
              asset,
              market[asset.symbol]!.priceMinor,
            ),
            favorite: favorites.contains(asset.symbol),
            heldUnits: positions[asset.symbol]?.units ?? 0,
            costMinor: positions[asset.symbol]?.costMinor ?? 0,
            valueMinor: _calc.value(
              asset,
              positions[asset.symbol]?.units ?? 0,
              market[asset.symbol]!.priceMinor,
            ),
          ),
      ],
    );
  }

  @override
  Future<List<Candle>> candles(String symbol, CandleRange range) async {
    await sync();
    final dao = await _repository.read();
    final asset = catalog.asset(symbol);
    final row = await dao.marketRow(symbol);
    final current = CryptoPriceEngine(
      row.seed,
    ).candle(asset, row.hour, row.hourOpenMinor, steps: row.step);
    final span = range.span;
    final source = await dao.candles(
      symbol,
      range.resolution,
      fromBucket: span == null
          ? 0
          : (range.resolution == 'h' ? row.hour : row.hour ~/ 24) - span + 1,
    );
    if (range.resolution == 'h') {
      source.add(current);
    } else {
      final today = current.withBucket(row.hour ~/ 24);
      if (source.isNotEmpty && source.last.bucket == today.bucket) {
        source.last = source.last.merge(today);
      } else {
        source.add(today);
      }
    }
    return const CryptoCandlesBuilder().build(source, range);
  }

  @override
  Future<CryptoResult> deposit(int amountMinor) => _transfer(
    DatabaseConstants.accountChecking,
    DatabaseConstants.accountCrypto,
    amountMinor,
    'deposit',
  );

  @override
  Future<CryptoResult> withdraw(int amountMinor) => _transfer(
    DatabaseConstants.accountCrypto,
    DatabaseConstants.accountChecking,
    amountMinor,
    'withdraw',
  );

  Future<CryptoResult> _transfer(
    String from,
    String to,
    int amount,
    String kind,
  ) async {
    if (amount < 100) {
      return const CryptoResult.failed(CryptoFailure.invalidAmount);
    }
    final result = await _repository.transaction((dao) async {
      final check = _validator.funds(amount, await dao.balance(from));
      if (!check.isSuccess) return check;
      await dao.addToBalance(from, -amount);
      await dao.addToBalance(to, amount);
      await dao.record(kind: kind, totalMinor: amount, at: _ms);
      await dao.db.insert('bank_transfers', {
        'from_account_id': from,
        'to_account_id': to,
        'amount_minor': amount,
        'kind': kind,
        'created_at': _ms,
      });
      return check;
    });
    if (result.isSuccess) {
      AccountBalanceEvents.notify();
    }
    return result;
  }

  @override
  Future<QuoteLock> lockQuote(String symbol) async {
    await sync();
    if (_clockRollback) {
      throw StateError(
        'L’horloge de l’appareil a reculé. Les ordres sont bloqués '
        'jusqu’au retour à une heure cohérente.',
      );
    }
    final row = await (await _repository.read()).marketRow(symbol);
    return QuoteLock(
      symbol: symbol,
      priceMinor: row.priceMinor,
      feeBps: _fees.rateBps(symbol, row.hour),
      availableUnits: row.availableUnits,
      createdAt: now(),
    );
  }

  @override
  CryptoOrder previewBuy(QuoteLock lock, int amountMinor) {
    final asset = catalog.asset(lock.symbol);
    if (amountMinor <= 0) return _buyOrderForUnits(lock, asset, 0);

    var low = 0;
    var high = _calc.unitsFor(asset, amountMinor, lock.priceMinor);
    final budget = BigInt.from(amountMinor);
    while (low < high) {
      final units = low + (high - low + 1) ~/ 2;
      if (_buyTotalMinor(lock, asset, units) <= budget) {
        low = units;
      } else {
        high = units - 1;
      }
    }
    return _buyOrderForUnits(lock, asset, low);
  }

  @override
  CryptoOrder previewBuyUnits(QuoteLock lock, int units) {
    final asset = catalog.asset(lock.symbol);
    final safeUnits = units > 0 ? units : 0;
    return _buyOrderForUnits(lock, asset, safeUnits);
  }

  @override
  CryptoOrder previewSell(QuoteLock lock, int units) {
    final asset = catalog.asset(lock.symbol);
    final impactBps = _impactBps(
      units,
      lock.availableUnits,
      symbol: lock.symbol,
      buy: false,
    );
    final executionPriceMinor = _impactPrice(
      lock.priceMinor,
      impactBps,
      buy: false,
    );
    final gross = units <= 0
        ? 0
        : _calc.value(asset, units, executionPriceMinor);
    final fees = _fees.fee(gross, lock.feeBps);
    return CryptoOrder(
      units: units,
      subtotalMinor: gross,
      feesMinor: fees,
      totalMinor: (BigInt.from(gross) - BigInt.from(fees)).toInt(),
      executionPriceMinor: executionPriceMinor,
      impactBps: impactBps,
    );
  }

  int _impactBps(
    int units,
    int availableUnits, {
    required String symbol,
    required bool buy,
  }) {
    if (units <= 0) return 0;
    if (availableUnits <= 0) return _maxImpactBps;
    final consumed = buy
        ? _consumedBuyBySymbol[symbol] ?? 0
        : _consumedSellBySymbol[symbol] ?? 0;
    final cumulativeUnits = BigInt.from(units) + BigInt.from(consumed);
    final impact =
        cumulativeUnits * BigInt.from(1000) ~/ BigInt.from(availableUnits);
    return impact.toInt().clamp(0, _maxImpactBps).toInt();
  }

  CryptoOrder _buyOrderForUnits(QuoteLock lock, CryptoAsset asset, int units) {
    final impactBps = _impactBps(
      units,
      lock.availableUnits,
      symbol: lock.symbol,
      buy: true,
    );
    final executionPriceMinor = _impactPrice(
      lock.priceMinor,
      impactBps,
      buy: true,
    );
    final subtotal = _buySubtotal(asset, units, executionPriceMinor);
    final fees = _fees.feeBigInt(subtotal, lock.feeBps);
    return CryptoOrder(
      units: units,
      subtotalMinor: subtotal.toInt(),
      feesMinor: fees.toInt(),
      totalMinor: (subtotal + fees).toInt(),
      executionPriceMinor: executionPriceMinor,
      impactBps: impactBps,
    );
  }

  BigInt _buyTotalMinor(QuoteLock lock, CryptoAsset asset, int units) {
    final impactBps = _impactBps(
      units,
      lock.availableUnits,
      symbol: lock.symbol,
      buy: true,
    );
    final executionPriceMinor = _impactPrice(
      lock.priceMinor,
      impactBps,
      buy: true,
    );
    final subtotal = _buySubtotal(asset, units, executionPriceMinor);
    return subtotal + _fees.feeBigInt(subtotal, lock.feeBps);
  }

  BigInt _buySubtotal(CryptoAsset asset, int units, int priceMinor) {
    if (units <= 0) return BigInt.zero;
    final raw = BigInt.from(units) * BigInt.from(priceMinor);
    final unitsPerPrice = asset.unitsPerPrice;
    return (raw + unitsPerPrice - BigInt.one) ~/ unitsPerPrice;
  }

  int _impactPrice(int priceMinor, int impactBps, {required bool buy}) {
    final adjustment =
        BigInt.from(priceMinor) * BigInt.from(impactBps) ~/ BigInt.from(10000);
    final adjusted = BigInt.from(priceMinor) + (buy ? adjustment : -adjustment);
    return (adjusted < BigInt.one ? BigInt.one : adjusted).toInt();
  }

  @override
  Future<CryptoResult> buy(QuoteLock lock, int amountMinor) =>
      _buyWithOrder(lock, previewBuy(lock, amountMinor));

  @override
  Future<CryptoResult> buyUnits(QuoteLock lock, int units) =>
      _buyWithOrder(lock, previewBuyUnits(lock, units));

  Future<CryptoResult> _buyWithOrder(QuoteLock lock, CryptoOrder order) async {
    if (_clockRollback || now().isBefore(lock.createdAt)) {
      return const CryptoResult.failed(CryptoFailure.clockRollback);
    }
    final result = await _repository.transaction((dao) async {
      final row = await dao.marketRow(lock.symbol);
      final check = _validator.buy(
        expired: _usedLocks[lock] == true || lock.isExpired(now()),
        units: order.units,
        availableUnits: row.availableUnits,
        totalMinor: order.totalMinor,
        balanceMinor: await dao.balance(DatabaseConstants.accountCrypto),
      );
      if (!check.isSuccess) return check;
      _usedLocks[lock] = true;
      final position = (await dao.positions())[lock.symbol];
      await dao.addToBalance(
        DatabaseConstants.accountCrypto,
        -order.totalMinor,
      );
      await dao.setAvailable(lock.symbol, row.availableUnits - order.units);
      await dao.savePosition(
        lock.symbol,
        (position?.units ?? 0) + order.units,
        (position?.costMinor ?? 0) + order.totalMinor,
      );
      await dao.record(
        kind: 'buy',
        ref: lock.symbol,
        units: order.units,
        priceMinor: order.executionPriceMinor,
        feesMinor: order.feesMinor,
        totalMinor: order.totalMinor,
        at: _ms,
      );
      return check;
    });
    if (result.isSuccess) {
      _consumedBuyBySymbol.update(
        lock.symbol,
        (value) => value + order.units,
        ifAbsent: () => order.units,
      );
      AccountBalanceEvents.notify();
    }
    return result;
  }

  @override
  Future<CryptoResult> sell(QuoteLock lock, int units) async {
    if (_clockRollback || now().isBefore(lock.createdAt)) {
      return const CryptoResult.failed(CryptoFailure.clockRollback);
    }
    final result = await _repository.transaction((dao) async {
      final order = previewSell(lock, units);
      final position = (await dao.positions())[lock.symbol];
      final check = _validator.sell(
        expired: _usedLocks[lock] == true || lock.isExpired(now()),
        units: units,
        heldUnits: position?.units ?? 0,
        netMinor: order.totalMinor,
      );
      if (!check.isSuccess) return check;
      _usedLocks[lock] = true;
      final row = await dao.marketRow(lock.symbol);
      await dao.addToBalance(DatabaseConstants.accountCrypto, order.totalMinor);
      await dao.setAvailable(lock.symbol, row.availableUnits + units);
      await dao.savePosition(
        lock.symbol,
        position!.units - units,
        _calc.remainingCost(position.costMinor, position.units, units),
      );
      final ledgerId = await dao.record(
        kind: 'sell',
        ref: lock.symbol,
        units: units,
        priceMinor: order.executionPriceMinor,
        feesMinor: order.feesMinor,
        totalMinor: order.totalMinor,
        at: _ms,
      );
      final remainingCost = _calc.remainingCost(
        position.costMinor,
        position.units,
        units,
      );
      final disposedCost = position.costMinor - remainingCost;
      final realizedGain = order.totalMinor > disposedCost
          ? order.totalMinor - disposedCost
          : 0;
      await TaxService.recordTaxableEvent(
        dao.db,
        source: TaxSource.crypto,
        reference: 'crypto-ledger:$ledgerId',
        description: 'Plus-value réalisée sur ${lock.symbol}',
        amountMinor: realizedGain,
        atMs: _ms,
      );
      return check;
    });
    if (result.isSuccess) {
      _consumedSellBySymbol.update(
        lock.symbol,
        (value) => value + units,
        ifAbsent: () => units,
      );
      AccountBalanceEvents.notify();
    }
    return result;
  }

  @override
  Future<CryptoResult> buyCollectible(String id) async {
    await sync();
    final result = await _repository.transaction((dao) async {
      final item = catalog.collectible(id);
      if (item.kind == CollectibleKind.skin) {
        return const CryptoResult.failed(CryptoFailure.realMoneyUnavailable);
      }
      if (_clockRollback) {
        return const CryptoResult.failed(CryptoFailure.clockRollback);
      }
      if ((await dao.ownedCollectibles()).contains(id)) {
        return const CryptoResult.failed(CryptoFailure.alreadyOwned);
      }
      final symbol = item.priceCurrency!;
      final units = item.priceUnits!;
      final position = (await dao.positions())[symbol];
      final heldUnits = position?.units ?? 0;
      if (heldUnits < units) {
        return const CryptoResult.failed(CryptoFailure.insufficientHoldings);
      }
      final market = await dao.marketRow(symbol);
      final asset = catalog.asset(symbol);
      final equivalentMinor = _calc.cost(asset, units, market.priceMinor);
      final check = _validator.sell(
        expired: false,
        units: units,
        heldUnits: heldUnits,
        netMinor: equivalentMinor,
      );
      if (!check.isSuccess) return check;
      await dao.savePosition(
        symbol,
        heldUnits - units,
        _calc.remainingCost(position!.costMinor, heldUnits, units),
      );
      await dao.setAvailable(symbol, market.availableUnits + units);
      await dao.addCollectible(id, item.kind.name, equivalentMinor, _ms);
      final ledgerId = await dao.record(
        kind: item.kind.name,
        ref: id,
        units: units,
        priceMinor: market.priceMinor,
        totalMinor: equivalentMinor,
        at: _ms,
      );
      final remainingCost = _calc.remainingCost(
        position.costMinor,
        heldUnits,
        units,
      );
      final disposedCost = position.costMinor - remainingCost;
      final realizedGain = equivalentMinor > disposedCost
          ? equivalentMinor - disposedCost
          : 0;
      await TaxService.recordTaxableEvent(
        dao.db,
        source: TaxSource.crypto,
        reference: 'crypto-ledger:$ledgerId',
        description: 'Plus-value réalisée à l’acquisition du NFT ${item.name}',
        amountMinor: realizedGain,
        atMs: _ms,
      );
      return check;
    });
    if (result.isSuccess) {
      final item = catalog.collectible(id);
      if (item.priceUnits != null) {
        _consumedSellBySymbol.update(
          item.priceCurrency!,
          (value) => value + item.priceUnits!,
          ifAbsent: () => item.priceUnits!,
        );
      }
      AccountBalanceEvents.notify();
    }
    return result;
  }

  @override
  Future<void> setFavorite(String symbol, bool favorite) async =>
      (await _repository.read()).setFavorite(symbol, favorite);
}
