import 'package:sqflite/sqflite.dart';

import '../../../../core/database/database_constants.dart';
import '../rules/pricing/crypto_candles_builder.dart';
import 'tables/crypto_candles_table.dart';
import 'tables/crypto_collectibles_table.dart';
import 'tables/crypto_favorites_table.dart';
import 'tables/crypto_ledger_table.dart';
import 'tables/crypto_market_state_table.dart';
import 'tables/crypto_positions_table.dart';

/// Schéma du module (version 2 de la base).
class CryptoSchema {
  const CryptoSchema._();

  static Future<void> migrate(DatabaseExecutor db) async {
    for (final statement in const [
      createCryptoLedgerTable,
      createCryptoPositionsTable,
      createCryptoCandlesTable,
      createCryptoFavoritesTable,
      createCryptoCollectiblesTable,
      createCryptoMarketStateTable,
    ]) {
      await db.execute(statement);
    }
    await db.insert('bank_accounts', {
      'id': DatabaseConstants.accountCrypto,
      'balance_minor': 0,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }
}

class MarketRow {
  const MarketRow({
    required this.symbol,
    required this.seed,
    required this.hour,
    required this.hourOpenMinor,
    required this.step,
    required this.priceMinor,
    required this.availableUnits,
  });

  final String symbol;
  final int seed;
  final int hour;
  final int hourOpenMinor;
  final int step;
  final int priceMinor;
  final int availableUnits;

  Map<String, Object> toMap() => {
    'symbol': symbol,
    'seed': seed,
    'hour': hour,
    'hour_open_minor': hourOpenMinor,
    'step': step,
    'price_minor': priceMinor,
    'available_units': availableUnits,
  };

  factory MarketRow.fromMap(Map<String, Object?> m) => MarketRow(
    symbol: m['symbol']! as String,
    seed: m['seed']! as int,
    hour: m['hour']! as int,
    hourOpenMinor: m['hour_open_minor']! as int,
    step: m['step']! as int,
    priceMinor: m['price_minor']! as int,
    availableUnits: m['available_units']! as int,
  );
}

/// Accès SQL, utilisable sur la base ou dans une transaction.
class CryptoDao {
  const CryptoDao(this.db);

  final DatabaseExecutor db;

  Future<int> balance(String account) async {
    final rows = await db.query(
      'bank_accounts',
      where: 'id = ?',
      whereArgs: [account],
    );
    return rows.isEmpty ? 0 : rows.first['balance_minor']! as int;
  }

  Future<void> addToBalance(String account, int delta) async {
    final changed = await db.rawUpdate(
      'UPDATE bank_accounts SET balance_minor = balance_minor + ? WHERE id = ?',
      [delta, account],
    );
    if (changed != 1) throw StateError('Compte introuvable : $account');
  }

  Future<Map<String, MarketRow>> market() async => {
    for (final m in await db.query(cryptoMarketStateTable))
      m['symbol']! as String: MarketRow.fromMap(m),
  };

  Future<MarketRow> marketRow(String symbol) async => MarketRow.fromMap(
    (await db.query(
      cryptoMarketStateTable,
      where: 'symbol = ?',
      whereArgs: [symbol],
    )).single,
  );

  Future<void> saveMarket(MarketRow row) => db.insert(
    cryptoMarketStateTable,
    row.toMap(),
    conflictAlgorithm: ConflictAlgorithm.replace,
  );

  Future<void> setAvailable(String symbol, int units) => db.update(
    cryptoMarketStateTable,
    {'available_units': units},
    where: 'symbol = ?',
    whereArgs: [symbol],
  );

  Future<List<Candle>> candles(
    String symbol,
    String resolution, {
    int fromBucket = 0,
  }) async {
    final rows = await db.query(
      cryptoCandlesTable,
      where: 'symbol = ? AND resolution = ? AND bucket >= ?',
      whereArgs: [symbol, resolution, fromBucket],
      orderBy: 'bucket',
    );
    return [
      for (final m in rows)
        Candle(
          bucket: m['bucket']! as int,
          openMinor: m['open_minor']! as int,
          highMinor: m['high_minor']! as int,
          lowMinor: m['low_minor']! as int,
          closeMinor: m['close_minor']! as int,
          volume: m['volume']! as int,
        ),
    ];
  }

  static Map<String, Object> candleMap(String symbol, String res, Candle c) => {
    'symbol': symbol,
    'resolution': res,
    'bucket': c.bucket,
    'open_minor': c.openMinor,
    'high_minor': c.highMinor,
    'low_minor': c.lowMinor,
    'close_minor': c.closeMinor,
    'volume': c.volume,
  };

  Future<void> pruneHourly(int beforeHour) => db.delete(
    cryptoCandlesTable,
    where: "resolution = 'h' AND bucket < ?",
    whereArgs: [beforeHour],
  );

  Future<Map<String, ({int units, int costMinor})>> positions() async => {
    for (final m in await db.query(cryptoPositionsTable))
      m['symbol']! as String: (
        units: m['units']! as int,
        costMinor: m['cost_minor']! as int,
      ),
  };

  Future<void> savePosition(String symbol, int units, int costMinor) async {
    if (units == 0) {
      await db.delete(
        cryptoPositionsTable,
        where: 'symbol = ?',
        whereArgs: [symbol],
      );
    } else {
      await db.insert(cryptoPositionsTable, {
        'symbol': symbol,
        'units': units,
        'cost_minor': costMinor,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<Set<String>> favorites() async => {
    for (final m in await db.query(cryptoFavoritesTable))
      m['symbol']! as String,
  };

  Future<void> setFavorite(String symbol, bool favorite) => favorite
      ? db.insert(cryptoFavoritesTable, {
          'symbol': symbol,
        }, conflictAlgorithm: ConflictAlgorithm.ignore)
      : db.delete(
          cryptoFavoritesTable,
          where: 'symbol = ?',
          whereArgs: [symbol],
        );

  Future<Set<String>> ownedCollectibles() async => {
    for (final m in await db.query(cryptoCollectiblesTable)) m['id']! as String,
  };

  Future<void> addCollectible(String id, String kind, int price, int at) =>
      db.insert(cryptoCollectiblesTable, {
        'id': id,
        'kind': kind,
        'price_minor': price,
        'acquired_at': at,
      });

  Future<void> record({
    required String kind,
    String? ref,
    int units = 0,
    int priceMinor = 0,
    int feesMinor = 0,
    required int totalMinor,
    required int at,
  }) => db.insert(cryptoLedgerTable, {
    'kind': kind,
    'ref': ref,
    'units': units,
    'price_minor': priceMinor,
    'fees_minor': feesMinor,
    'total_minor': totalMinor,
    'created_at': at,
  });
}
