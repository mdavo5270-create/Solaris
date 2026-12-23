import 'package:sqflite/sqflite.dart';

import '../../../../core/database/database_constants.dart';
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

  @override
  DateTime now() => _clock();

  int get _ms => now().millisecondsSinceEpoch;

  /// Avance le marché jusqu'à l'instant présent (crée l'historique au
  /// premier lancement). Le résultat ne dépend pas de la fréquence d'appel.
  Future<void> sync() => _repository.transaction((dao) async {
    final hour = _ms ~/ _hourMs;
    final step = (_ms % _hourMs) ~/ (_hourMs ~/ 12) + 1;
    final market = await dao.market();
    final batchRows = <Map<String, Object>>[];

    for (final asset in catalog.assets) {
      final row = market[asset.symbol];
      if (row != null &&
          (hour < row.hour || (hour == row.hour && step <= row.step))) {
        continue;
      }
      final engine = CryptoPriceEngine(row?.seed ?? seed);
      var cursor = row?.hour ?? hour - historyDays * 24;
      var open = row?.hourOpenMinor ?? asset.priceMinor;
      final daily = <int, Candle>{};
      for (; cursor < hour; cursor++) {
        final candle = engine.candle(asset, cursor, open);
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
    final hour = _ms ~/ _hourMs;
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
  ) => _repository.transaction((dao) async {
    final check = _validator.funds(amount, await dao.balance(from));
    if (!check.isSuccess) return check;
    await dao.addToBalance(from, -amount);
    await dao.addToBalance(to, amount);
    await dao.record(kind: kind, totalMinor: amount, at: _ms);
    return check;
  });

  @override
  Future<QuoteLock> lockQuote(String symbol) async {
    await sync();
    final row = await (await _repository.read()).marketRow(symbol);
    return QuoteLock(
      symbol: symbol,
      priceMinor: row.priceMinor,
      feeBps: _fees.rateBps(symbol, row.hour),
      createdAt: now(),
    );
  }

  @override
  CryptoOrder previewBuy(QuoteLock lock, int amountMinor) {
    final asset = catalog.asset(lock.symbol);
    final units = amountMinor <= 0
        ? 0
        : _calc.unitsFor(asset, amountMinor, lock.priceMinor);
    final subtotal = _calc.cost(asset, units, lock.priceMinor);
    final fees = _fees.fee(subtotal, lock.feeBps);
    return CryptoOrder(
      units: units,
      subtotalMinor: subtotal,
      feesMinor: fees,
      totalMinor: subtotal + fees,
    );
  }

  @override
  CryptoOrder previewSell(QuoteLock lock, int units) {
    final asset = catalog.asset(lock.symbol);
    final gross = units <= 0 ? 0 : _calc.value(asset, units, lock.priceMinor);
    final fees = _fees.fee(gross, lock.feeBps);
    return CryptoOrder(
      units: units,
      subtotalMinor: gross,
      feesMinor: fees,
      totalMinor: gross - fees,
    );
  }

  @override
  Future<CryptoResult> buy(QuoteLock lock, int amountMinor) =>
      _repository.transaction((dao) async {
        final order = previewBuy(lock, amountMinor);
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
          priceMinor: lock.priceMinor,
          feesMinor: order.feesMinor,
          totalMinor: order.totalMinor,
          at: _ms,
        );
        return check;
      });

  @override
  Future<CryptoResult> sell(QuoteLock lock, int units) =>
      _repository.transaction((dao) async {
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
        await dao.addToBalance(
          DatabaseConstants.accountCrypto,
          order.totalMinor,
        );
        await dao.setAvailable(lock.symbol, row.availableUnits + units);
        await dao.savePosition(
          lock.symbol,
          position!.units - units,
          _calc.remainingCost(position.costMinor, position.units, units),
        );
        await dao.record(
          kind: 'sell',
          ref: lock.symbol,
          units: units,
          priceMinor: lock.priceMinor,
          feesMinor: order.feesMinor,
          totalMinor: order.totalMinor,
          at: _ms,
        );
        return check;
      });

  @override
  Future<CryptoResult> buyCollectible(String id) => _repository.transaction((
    dao,
  ) async {
    final item = catalog.collectible(id);
    if ((await dao.ownedCollectibles()).contains(id)) {
      return const CryptoResult.failed(CryptoFailure.alreadyOwned);
    }
    final check = _validator.funds(
      item.priceMinor,
      await dao.balance(DatabaseConstants.accountCrypto),
    );
    if (!check.isSuccess) return check;
    await dao.addToBalance(DatabaseConstants.accountCrypto, -item.priceMinor);
    await dao.addCollectible(id, item.kind.name, item.priceMinor, _ms);
    await dao.record(
      kind: item.kind.name,
      ref: id,
      units: 1,
      priceMinor: item.priceMinor,
      totalMinor: item.priceMinor,
      at: _ms,
    );
    return check;
  });

  @override
  Future<void> setFavorite(String symbol, bool favorite) async =>
      (await _repository.read()).setFavorite(symbol, favorite);
}
