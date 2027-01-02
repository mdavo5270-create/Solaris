import 'package:sqflite/sqflite.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_constants.dart';
import '../../../../core/database/daos/business_dao.dart';
import '../../../../core/engine/offline_calculator.dart';
import '../../../wallet/rules/wallet_card_rules.dart';
import '../../../business/holding/data/holding_dao.dart';
import '../../../business/holding/rules/holding_config.dart';
import '../catalog/stock_definition.dart';
import '../contracts/stocks_api.dart';
import '../rules/execution/fill_calculator.dart';
import '../rules/dividends/dividend_schedule.dart';
import '../rules/dividends/ex_dividend_adjuster.dart';
import '../rules/pricing/deterministic_random.dart';
import '../rules/pricing/price_pipeline.dart';
import '../rules/pricing/stock_market_config.dart';
import '../../../business/holding/rules/holding_rules.dart';
import '../rules/market/int_math.dart';
import '../rules/market/market_engine.dart';
import '../rules/orders/order_rules.dart';
import 'market_session.dart';
import '../../../profil/taxes/application/tax_service.dart';
import '../../../profil/taxes/rules/tax_rules.dart';

class StocksDao {
  StocksDao({Future<Database> Function()? databaseProvider})
    : _databaseProvider = databaseProvider ?? (() => AppDatabase.instance);

  final Future<Database> Function() _databaseProvider;

  Future<Database> get _db => _databaseProvider();

  Future<void> initializeMarket(
    List<StockDefinition> catalog,
    StockMarketConfig config,
  ) async {
    final db = await _db;
    await db.transaction((txn) async {
      final profiles = await txn.query('game_profile', where: 'id = 1');
      if (profiles.isEmpty) {
        throw StateError('Game profile was not initialized');
      }
      final profile = profiles.single;
      final worldSeed = profile['world_seed'] as int;
      final currentTick = profile['current_tick'] as int;
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final stock in catalog) {
        final states = await txn.query(
          'market_state',
          where: 'ticker = ?',
          whereArgs: [stock.ticker],
          limit: 1,
        );
        final positions = await txn.query(
          'stock_positions',
          columns: const ['quantity'],
          where: 'ticker = ?',
          whereArgs: [stock.ticker],
          limit: 1,
        );
        final owned = positions.isEmpty
            ? 0
            : positions.single['quantity'] as int;
        if (states.isEmpty) {
          await txn.insert('market_state', {
            'ticker': stock.ticker,
            'price_minor': stock.initialPriceMinor,
            'tick': currentTick,
            'seed': worldSeed,
            'updated_at': now,
            'float_shares': stock.floatShares,
            'available_shares': stock.floatShares - owned,
          });
        } else if (states.single['float_shares'] == 0) {
          await txn.update(
            'market_state',
            {
              'float_shares': stock.floatShares,
              'available_shares': (stock.floatShares - owned).clamp(
                0,
                stock.floatShares,
              ),
            },
            where: 'ticker = ?',
            whereArgs: [stock.ticker],
          );
        }
        await _seedHistory(
          txn,
          stock: stock,
          worldSeed: worldSeed,
          config: config,
          timeframes: const {'5m'},
        );
      }
    });
  }

  Future<void> ensureCandleHistory(
    StockDefinition stock,
    StockMarketConfig config,
    CandleResolution resolution,
  ) async {
    if (resolution == CandleResolution.fiveMinutes) return;
    final db = await _db;
    await db.transaction((txn) async {
      final profiles = await txn.query(
        'game_profile',
        columns: const ['world_seed'],
        where: 'id = 1',
      );
      if (profiles.isEmpty) {
        throw StateError('Game profile was not initialized');
      }
      await _seedHistory(
        txn,
        stock: stock,
        worldSeed: profiles.single['world_seed'] as int,
        config: config,
        timeframes: {_resolutionName(resolution)},
      );
    });
  }

  Future<int> catchUp(
    List<StockDefinition> catalog,
    StockMarketConfig config,
    DateTime now,
  ) async {
    final db = await _db;
    var advancedTicks = 0;
    await db.transaction((txn) async {
      final profiles = await txn.query('game_profile', where: 'id = 1');
      if (profiles.isEmpty) {
        throw StateError('Game profile was not initialized');
      }
      final profile = profiles.single;
      final lastTickAt = DateTime.fromMillisecondsSinceEpoch(
        profile['last_tick_at'] as int,
      );
      final calculator = OfflineCalculator(
        tickSeconds: config.tickSeconds,
        maximumTicks: config.offlineCatchUpMaxTicks,
      );
      advancedTicks = calculator.calculateTicks(now, lastTickAt);
      if (advancedTicks == 0) return;

      final nextTickAt = calculator.nextTickAt(
        now: now,
        lastTickAt: lastTickAt,
        ticks: advancedTicks,
      );
      await _advanceTicks(
        txn,
        catalog: catalog,
        config: config,
        ticks: advancedTicks,
        updatedAt: nextTickAt.millisecondsSinceEpoch,
      );
      await txn.update('game_profile', {
        'last_tick_at': nextTickAt.millisecondsSinceEpoch,
      }, where: 'id = 1');
    });
    return advancedTicks;
  }

  Future<Map<String, int>> getFirstCandleClosePrices(String timeframe) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
SELECT candle.ticker, candle.close_minor
FROM stock_candles AS candle
INNER JOIN (
  SELECT ticker, MIN(bucket_start_tick) AS first_bucket
  FROM stock_candles
  WHERE timeframe = ?
  GROUP BY ticker
) AS baseline
ON candle.ticker = baseline.ticker
AND candle.bucket_start_tick = baseline.first_bucket
WHERE candle.timeframe = ?
''',
      [timeframe, timeframe],
    );
    return {
      for (final row in rows)
        row['ticker'] as String: row['close_minor'] as int,
    };
  }

  Future<Map<String, int>> getClosestCandleClosePrices(
    String timeframe,
    int targetTick,
  ) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
SELECT candle.ticker, candle.close_minor
FROM stock_candles AS candle
WHERE candle.timeframe = ?
  AND candle.bucket_start_tick = (
    SELECT candidate.bucket_start_tick
    FROM stock_candles AS candidate
    WHERE candidate.ticker = candle.ticker
      AND candidate.timeframe = candle.timeframe
    ORDER BY ABS(candidate.bucket_start_tick - ?),
      CASE WHEN candidate.bucket_start_tick <= ? THEN 0 ELSE 1 END,
      candidate.bucket_start_tick ASC
    LIMIT 1
  )
GROUP BY candle.ticker
''',
      [timeframe, targetTick, targetTick],
    );
    return {
      for (final row in rows)
        row['ticker'] as String: row['close_minor'] as int,
    };
  }

  Future<int> getCashMinor(String accountId) async {
    final db = await _db;
    final rows = await db.query(
      'bank_accounts',
      columns: const ['balance_minor'],
      where: 'id = ?',
      whereArgs: [accountId],
    );
    if (rows.isEmpty) {
      throw StateError('Compte bancaire introuvable : $accountId');
    }
    return rows.single['balance_minor'] as int;
  }

  Future<bool> transfer(
    String fromAccountId,
    String toAccountId,
    int amountMinor,
  ) async {
    final kind = fromAccountId == DatabaseConstants.accountChecking
        ? 'deposit'
        : 'withdraw';
    return AccountTransferDao(databaseProvider: _databaseProvider).transfer(
      fromAccountId: fromAccountId,
      toAccountId: toAccountId,
      amountMinor: amountMinor,
      kind: kind,
    );
  }

  Future<int> getPriceMinor(String ticker) async {
    final db = await _db;
    final rows = await db.query(
      'market_state',
      columns: const ['price_minor'],
      where: 'ticker = ?',
      whereArgs: [ticker],
    );
    if (rows.isEmpty) throw StateError('Cours introuvable pour $ticker');
    return rows.single['price_minor'] as int;
  }

  Future<Map<String, int>> getMarketPrices(
    List<StockDefinition> catalog,
    StockMarketConfig config,
  ) async {
    final db = await _db;
    final rows = await db.query(
      'market_state',
      columns: const ['ticker', 'price_minor'],
    );
    return {
      for (final row in rows)
        row['ticker'] as String: row['price_minor'] as int,
    };
  }

  Future<Map<String, int>> getAvailableShares() async {
    final db = await _db;
    final rows = await db.query(
      'market_state',
      columns: const ['ticker', 'available_shares'],
    );
    return {
      for (final row in rows)
        row['ticker'] as String: row['available_shares'] as int,
    };
  }

  Future<({Set<String> targets, Set<String> sealed})> getHoldingMarkers(
    List<StockDefinition> catalog,
  ) async {
    final db = await _db;
    return db.transaction((txn) async {
      final state = await const BusinessDao().holdingState(txn);
      final sealed = (await txn.query(
        'holding_sealed_positions',
      )).map((row) => row['ticker']! as String).toSet();
      if (state != null && state['status'] != 'cloturee') {
        final targets = (await txn.query(
          'holding_targets',
        )).map((row) => row['ticker']! as String).toSet();
        return (targets: targets, sealed: sealed);
      }
      final prices = {
        for (final row in await txn.query(
          'market_state',
          columns: const ['ticker', 'price_minor', 'float_shares'],
        ))
          row['ticker']! as String: (
            row['price_minor']! as int,
            row['float_shares']! as int,
          ),
      };
      final shares = {
        for (final row in await txn.query(
          'stock_positions',
          columns: const ['ticker', 'quantity'],
        ))
          row['ticker']! as String: row['quantity']! as int,
      };
      final top = HoldingRules.topTargets([
        for (final stock in catalog)
          HoldingCompanyShare(
            ticker: stock.ticker,
            totalShares: stock.totalShares,
            floatShares: prices[stock.ticker]?.$2 ?? stock.floatShares,
            currentPriceMinor:
                prices[stock.ticker]?.$1 ?? stock.initialPriceMinor,
            ownedShares: shares[stock.ticker] ?? 0,
            dividendYieldBps: stock.dividendYieldBps,
          ),
      ]);
      return (
        targets: top.map((company) => company.ticker).toSet(),
        sealed: sealed,
      );
    });
  }

  Future<Map<String, Object?>?> getPositionRow(String ticker) async {
    final db = await _db;
    final rows = await db.query(
      'stock_positions',
      where: 'ticker = ?',
      whereArgs: [ticker],
      limit: 1,
    );
    return rows.isEmpty ? null : Map<String, Object?>.from(rows.single);
  }

  Future<List<Map<String, Object?>>> getPositionRows() async {
    final db = await _db;
    final rows = await db.query('stock_positions');
    return rows.map(Map<String, Object?>.from).toList(growable: false);
  }

  Future<List<StockCandle>> getCandles(
    String ticker,
    CandleResolution resolution,
  ) async {
    final db = await _db;
    final rows = await db.query(
      'stock_candles',
      where: 'ticker = ? AND timeframe = ?',
      whereArgs: [ticker, _resolutionName(resolution)],
      orderBy: 'bucket_start_tick DESC',
      limit: _resolutionLimit(resolution),
    );
    return rows.reversed
        .map(
          (row) => StockCandle(
            bucketStartTick: row['bucket_start_tick'] as int,
            openMinor: row['open_minor'] as int,
            highMinor: row['high_minor'] as int,
            lowMinor: row['low_minor'] as int,
            closeMinor: row['close_minor'] as int,
            volume: row['volume'] as int,
          ),
        )
        .toList(growable: false);
  }

  Future<bool> isFavorite(String ticker) async {
    final db = await _db;
    final rows = await db.query(
      'stock_favorites',
      columns: const ['ticker'],
      where: 'ticker = ?',
      whereArgs: [ticker],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> setFavorite(String ticker, bool isFavorite) async {
    final db = await _db;
    if (isFavorite) {
      await db.insert('stock_favorites', {
        'ticker': ticker,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    } else {
      await db.delete(
        'stock_favorites',
        where: 'ticker = ?',
        whereArgs: [ticker],
      );
    }
  }

  Future<int> getDividendTotalMinor(String ticker) async {
    final db = await _db;
    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(amount_minor), 0) AS total_minor FROM stock_dividend_ledger WHERE ticker = ?',
      [ticker],
    );
    return rows.single['total_minor'] as int;
  }

  Future<Map<String, Object?>> getAccount(String id) async {
    final db = await _db;
    final rows = await db.query(
      'bank_accounts',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) throw StateError('Compte bancaire introuvable : $id');
    return Map<String, Object?>.from(rows.single);
  }

  Future<int> getCurrentTick() async {
    final db = await _db;
    final rows = await db.query(
      'game_profile',
      columns: const ['current_tick'],
      where: 'id = 1',
    );
    if (rows.isEmpty) throw StateError('Game profile was not initialized');
    return rows.single['current_tick'] as int;
  }

  Future<int> getMarketTick(String ticker) async {
    final db = await _db;
    final rows = await db.query(
      'market_state',
      columns: const ['tick'],
      where: 'ticker = ?',
      whereArgs: [ticker],
    );
    if (rows.isEmpty) throw StateError('Cours introuvable pour $ticker');
    return rows.single['tick'] as int;
  }

  Future<OrderResult> buy(
    StockDefinition stock,
    int quantity,
    FillCalculator calculator,
  ) => _marketOrder(stock, calculator, OrderSide.buy, (session) => quantity);

  Future<OrderResult> buyForAmount(
    StockDefinition stock,
    int amountMinor,
    FillCalculator calculator,
  ) async {
    if (amountMinor <= 0) return OrderResult.invalidQuantity;
    OrderResult? refusal;
    final result = await _marketOrder(stock, calculator, OrderSide.buy, (
      session,
    ) {
      if (session.cash < amountMinor) {
        refusal = OrderResult.insufficientFunds;
      } else if (session.asset(stock.ticker).available == 0) {
        refusal = OrderResult.insufficientAvailableShares;
      }
      return refusal != null ? 0 : session.maxBuy(stock.ticker, amountMinor);
    });
    return refusal ?? result;
  }

  Future<OrderResult> sell(
    StockDefinition stock,
    int quantity,
    FillCalculator calculator,
  ) => _marketOrder(stock, calculator, OrderSide.sell, (session) => quantity);

  Future<OrderResult> sellAll(
    StockDefinition stock,
    FillCalculator calculator,
  ) async {
    var held = 0;
    final result = await _marketOrder(stock, calculator, OrderSide.sell, (
      session,
    ) {
      held = session.freeShares(stock.ticker);
      return held;
    });
    return held <= 0 ? OrderResult.insufficientShares : result;
  }

  /// Ordre au marché immédiat, inscrit aussi dans l'historique des ordres.
  Future<OrderResult> _marketOrder(
    StockDefinition stock,
    FillCalculator calculator,
    OrderSide side,
    int Function(MarketSession session) quantityFor,
  ) async {
    final db = await _db;
    return db.transaction((txn) async {
      if (await const BusinessDao().isHoldingTickerSealed(txn, stock.ticker)) {
        return side == OrderSide.buy
            ? OrderResult.insufficientAvailableShares
            : OrderResult.insufficientShares;
      }
      final session = await MarketSession.load(
        txn,
        catalog: [stock],
        config: calculator.config,
        calculator: calculator,
      );
      final quantity = quantityFor(session);
      if (quantity <= 0) return OrderResult.invalidQuantity;
      final now = DateTime.now().millisecondsSinceEpoch;
      final grossBefore = session.ledger.length;
      final result = side == OrderSide.buy
          ? session.buy(stock.ticker, quantity, now)
          : session.sell(stock.ticker, quantity, now);
      if (result != OrderResult.filled) return result;
      final fill = session.ledger[grossBefore];
      final batch = txn.batch();
      session.persist(batch, now);
      batch.insert(
        'stock_orders',
        LiveOrder(
          ticker: stock.ticker,
          side: side,
          type: OrderType.market,
          tif: TimeInForce.gtc,
          status: OrderStatus.filled,
          quantity: quantity,
          filled: quantity,
          filledGross: quantity * (fill['price_minor']! as int),
          filledFees: fill['fees_minor']! as int,
          createdTick: session.tick,
          updatedAtMs: now,
        ).toRow(),
      );
      await batch.commit(noResult: true);
      for (final event in session.taxableEvents) {
        await TaxService.recordTaxableEvent(
          txn,
          source: event.source,
          reference: event.reference,
          description: event.description,
          amountMinor: event.amountMinor,
          atMs: event.atMs,
        );
      }
      return result;
    });
  }

  Future<void> _seedHistory(
    Transaction txn, {
    required StockDefinition stock,
    required int worldSeed,
    required StockMarketConfig config,
    Set<String>? timeframes,
  }) async {
    final periods = <({String name, int count, int ticks})>[
      (name: '5m', count: config.retention5m, ticks: 6),
      (name: '1h', count: config.retention1h, ticks: 72),
      (name: '1d', count: config.initialHistoryDays, ticks: 1728),
    ];
    for (final period in periods) {
      if (timeframes != null && !timeframes.contains(period.name)) continue;
      // Intervalle à générer, du plus ancien au plus récent.
      var count = period.count;
      var endBucket = 1 - period.ticks;
      int? anchorMinor;
      if (period.name == '5m') {
        final existing = await txn.query(
          'stock_candles',
          columns: const ['bucket_start_tick'],
          where: 'ticker = ? AND timeframe = ?',
          whereArgs: [stock.ticker, period.name],
          limit: 1,
        );
        if (existing.isNotEmpty) continue;
        final profile = await txn.query(
          'game_profile',
          columns: const ['current_tick'],
          where: 'id = 1',
        );
        final currentTick = profile.single['current_tick'] as int;
        if (currentTick > 0) {
          endBucket = _bucketStart(currentTick, period.ticks) - period.ticks;
        }
      } else {
        // Le rattrapage crée des bougies récentes : on complète donc tout ce
        // qui manque avant la plus ancienne, sans jamais la réécrire.
        final earliest = await txn.query(
          'stock_candles',
          columns: const ['bucket_start_tick', 'open_minor'],
          where: 'ticker = ? AND timeframe = ?',
          whereArgs: [stock.ticker, period.name],
          orderBy: 'bucket_start_tick ASC',
          limit: 1,
        );
        if (earliest.isNotEmpty) {
          final retention = period.name == '1h'
              ? config.retention1h
              : config.retention1d;
          final target = count < retention ? count : retention;
          final profile = await txn.query(
            'game_profile',
            columns: const ['current_tick'],
            where: 'id = 1',
          );
          final oldestWanted =
              _bucketStart(
                profile.single['current_tick'] as int,
                period.ticks,
              ) -
              (target - 1) * period.ticks;
          final first = earliest.single['bucket_start_tick'] as int;
          count = (first - oldestWanted) ~/ period.ticks;
          if (count <= 0) continue;
          endBucket = first - period.ticks;
          anchorMinor = earliest.single['open_minor'] as int;
        }
      }

      final rows = <Map<String, Object?>>[];
      var previousClose = stock.initialPriceMinor;
      final pipeline = PricePipeline(config: config);
      final prices = <int>[previousClose];
      for (var index = 0; index < count; index++) {
        final bucketStart = endBucket - (count - 1 - index) * period.ticks;
        final tick = bucketStart + period.ticks - 1;
        final close = pipeline.nextPrice(
          stock: stock,
          currentPriceMinor: previousClose,
          tick: tick,
          seed: worldSeed,
          regime: _regimeAt(worldSeed, tick, config),
        );
        prices.add(close);
        final candle = _makeCandle(
          stock: stock,
          ticker: period.name,
          tick: tick,
          bucketStart: bucketStart,
          openMinor: previousClose,
          closeMinor: close,
          worldSeed: worldSeed,
        );
        rows.add(candle);
        previousClose = close;
      }
      final divisor = BigInt.from(prices.last);
      final scaled = BigInt.from(anchorMinor ?? stock.initialPriceMinor);
      final batch = txn.batch();
      for (final row in rows) {
        batch.insert(
          'stock_candles',
          conflictAlgorithm: ConflictAlgorithm.ignore,
          {
            ...row,
            'open_minor':
                (BigInt.from(row['open_minor'] as int) * scaled ~/ divisor)
                    .toInt(),
            'high_minor':
                (BigInt.from(row['high_minor'] as int) * scaled ~/ divisor)
                    .toInt(),
            'low_minor':
                (BigInt.from(row['low_minor'] as int) * scaled ~/ divisor)
                    .toInt(),
            'close_minor':
                (BigInt.from(row['close_minor'] as int) * scaled ~/ divisor)
                    .toInt(),
          },
        );
      }
      await batch.commit(noResult: true);
    }
  }

  Map<String, Object?> _makeCandle({
    required StockDefinition stock,
    required String ticker,
    required int tick,
    required int bucketStart,
    required int openMinor,
    required int closeMinor,
    required int worldSeed,
  }) {
    const random = DeterministicRandom();
    final wickBps =
        1 +
        random.next(
              seed: worldSeed,
              ticker: '${stock.ticker}:$ticker:wick',
              tick: tick,
            ) %
            30;
    final top = openMinor > closeMinor ? openMinor : closeMinor;
    final bottom = openMinor < closeMinor ? openMinor : closeMinor;
    final volume =
        BigInt.from(stock.floatShares) *
        BigInt.from(
          1 +
              random.next(
                    seed: worldSeed,
                    ticker: '${stock.ticker}:$ticker:volume',
                    tick: tick,
                  ) %
                  10,
        ) ~/
        BigInt.from(100000);
    final highAdjustment =
        BigInt.from(top) * BigInt.from(wickBps) ~/ BigInt.from(10000);
    final lowAdjustment =
        BigInt.from(bottom) * BigInt.from(wickBps) ~/ BigInt.from(10000);
    final lowMinor = BigInt.from(bottom) - lowAdjustment;
    return {
      'ticker': stock.ticker,
      'timeframe': ticker,
      'bucket_start_tick': bucketStart,
      'open_minor': openMinor,
      'high_minor': (BigInt.from(top) + highAdjustment).toInt(),
      'low_minor': (lowMinor < BigInt.one ? BigInt.one : lowMinor).toInt(),
      'close_minor': closeMinor,
      'volume': volume < BigInt.one ? 1 : volume.toInt(),
    };
  }

  int _sqliteInt(BigInt value) {
    if (!value.isValidInt) {
      throw RangeError('Montant de dividende hors plage SQLite : $value');
    }
    return value.toInt();
  }

  /// Rejoue les ticks en mémoire (macro, annonces, agents, carnet, ordres,
  /// dividendes, bougies) puis écrit tout en un seul batch.
  Future<void> _advanceTicks(
    Transaction txn, {
    required List<StockDefinition> catalog,
    required StockMarketConfig config,
    required int ticks,
    required int updatedAt,
  }) async {
    final session = await MarketSession.load(
      txn,
      catalog: catalog,
      config: config,
    );
    for (final stock in catalog) {
      if (!session.assets.containsKey(stock.ticker)) {
        throw StateError('État de marché absent : ${stock.ticker}');
      }
    }
    final engine = session.engine;
    final currentTick = session.tick;
    final entitlementRows = await txn.query('stock_dividend_entitlements');
    final entitlements = {
      for (final row in entitlementRows)
        _entitlementKey(
          row['ticker'] as String,
          row['pay_tick'] as int,
        ): _DividendEntitlement(
          ticker: row['ticker'] as String,
          payTick: row['pay_tick'] as int,
          shares: row['shares'] as int,
          perShareMinor: row['per_share_minor'] as int,
        ),
    };
    final candles = <String, _CandleState>{};
    for (final resolution in _resolutions) {
      final rows = await txn.rawQuery(
        '''
SELECT candle.*
FROM stock_candles AS candle
INNER JOIN (
  SELECT ticker, MAX(bucket_start_tick) AS latest_bucket
  FROM stock_candles
  WHERE timeframe = ?
  GROUP BY ticker
) AS latest
ON candle.ticker = latest.ticker
AND candle.bucket_start_tick = latest.latest_bucket
WHERE candle.timeframe = ?
''',
        [resolution.name, resolution.name],
      );
      for (final row in rows) {
        candles[_candleKey(
          row['ticker'] as String,
          resolution.name,
        )] = _CandleState(
          bucketStartTick: row['bucket_start_tick'] as int,
          openMinor: row['open_minor'] as int,
          highMinor: row['high_minor'] as int,
          lowMinor: row['low_minor'] as int,
          closeMinor: row['close_minor'] as int,
          volume: row['volume'] as int,
        );
      }
    }
    const dividendSchedule = DividendSchedule();
    const exDividendAdjuster = ExDividendAdjuster();
    final touchedCandles = <String, _CandleWrite>{};
    final createdEntitlements = <String>{};
    final paidStoredEntitlements = <_DividendEntitlement>[];
    final dividendRows = <Map<String, Object?>>[];
    final taxableDividendEvents =
        <
          ({
            TaxSource source,
            String reference,
            String description,
            int amountMinor,
            int atMs,
          })
        >[];
    final holdingLedgerRows = <Map<String, Object?>>[];
    final sealedTickers = (await txn.query(
      'holding_sealed_positions',
    )).map((row) => row['ticker']! as String).toSet();
    Map<String, Object?>? holdingState;
    var holdingNextEventAtMs = 0;
    final holdingDao = HoldingDao(
      catalog: catalog,
      databaseProvider: _databaseProvider,
    );
    Future<void> refreshHoldingSchedule() async {
      final rows = await txn.query(
        'holding_state',
        where: "id = 1 AND status != 'cloturee'",
        limit: 1,
      );
      holdingState = rows.isEmpty ? null : rows.single;
      final state = holdingState;
      if (state == null || state['status'] != 'en_cours') {
        holdingNextEventAtMs = 0;
        return;
      }
      final stage = state['current_stage']! as int;
      if (stage >= 5) {
        holdingNextEventAtMs = 0;
        return;
      }
      final ends = state['stage_ends_at_ms'] as int?;
      if (stage != 0) {
        holdingNextEventAtMs = ends ?? 0;
        return;
      }
      final started = state['stage_started_at_ms']! as int;
      final sealedCount = Sqflite.firstIntValue(
        await txn.rawQuery(
          "SELECT COUNT(*) FROM holding_targets WHERE status = 'scelle'",
        ),
      )!;
      final nextAcquisitionAt =
          started +
          (sealedCount + 1) *
              HoldingConfig.stageDurationMs(0) ~/
              HoldingConfig.topCount;
      holdingNextEventAtMs = ends == null || nextAcquisitionAt < ends
          ? nextAcquisitionAt
          : ends;
    }

    await refreshHoldingSchedule();
    var holdingDividendMinor = BigInt.zero;
    var businessDividendMinor = BigInt.zero;
    final eventRows = <Map<String, Object?>>[];
    final tickMs = config.tickSeconds * 1000;
    final ordersByTicker = <String, List<LiveOrder>>{};
    for (final order in session.orders) {
      (ordersByTicker[order.ticker] ??= []).add(order);
    }

    for (var offset = 1; offset <= ticks; offset++) {
      final tick = currentTick + offset;
      final atMs = updatedAt - (ticks - offset) * tickMs;
      // Sur le web, le calcul tourne sur le fil de l'interface : on lui rend la
      // main régulièrement. La transaction reste ouverte.
      if (offset % 24 == 0) await Future<void>.delayed(Duration.zero);
      session.tick = tick;
      final context = engine.context(tick);
      for (final event in context.events) {
        eventRows.add(MarketSession.eventRow(event, atMs));
      }
      final oldPrices = <String, int>{};
      for (final stock in catalog) {
        final asset = session.assets[stock.ticker]!;
        final state = asset.state;
        asset
          ..consumedBuy = 0
          ..consumedSell = 0;
        final oldPrice = state.priceMinor;
        var newPrice = engine.step(stock, state, context);
        final yieldBps = state.dividendYieldBps;
        if (dividendSchedule.isEntitlementTick(tick) && yieldBps > 0) {
          final perShareMinor = exDividendAdjuster.dividendPerShareMinor(
            newPrice,
            yieldBps,
          );
          final shares = session.holdings[stock.ticker]?.quantity ?? 0;
          if (perShareMinor > 0 && shares > 0) {
            final key = _entitlementKey(stock.ticker, tick + 1);
            entitlements[key] = _DividendEntitlement(
              ticker: stock.ticker,
              payTick: tick + 1,
              shares: shares,
              perShareMinor: perShareMinor,
            );
            createdEntitlements.add(key);
          }
        }
        if (dividendSchedule.isPaymentTick(tick)) {
          final key = _entitlementKey(stock.ticker, tick);
          final entitlement = entitlements.remove(key);
          if (entitlement != null) {
            final grossDividend = _sqliteInt(
              BigInt.from(entitlement.shares) *
                  BigInt.from(entitlement.perShareMinor),
            );
            final isSealed =
                sealedTickers.contains(stock.ticker) && holdingState != null;
            final amountMinor = isSealed
                ? grossDividend
                : allowedEarningsMinor(
                    balanceMinor: session.cash + session.reservedCash,
                    earningsMinor: grossDividend,
                    capMinor: session.capMinor,
                  );
            if (amountMinor > 0) {
              if (isSealed) {
                holdingDividendMinor += BigInt.from(amountMinor);
                businessDividendMinor += BigInt.from(amountMinor);
                final cashBefore = holdingState!['cash_minor']! as int;
                holdingLedgerRows
                  ..add({
                    'event_type': 'dividend_received',
                    'direction': 'credit',
                    'amount_minor': amountMinor,
                    'balance_after_minor': _sqliteInt(
                      BigInt.from(cashBefore) + BigInt.from(amountMinor),
                    ),
                    'ticker': stock.ticker,
                    'note': 'Dividende reçu sur une position scellée.',
                    'created_at_ms': atMs,
                  })
                  ..add({
                    'event_type': 'dividend_paid_to_business',
                    'direction': 'debit',
                    'amount_minor': amountMinor,
                    'balance_after_minor': cashBefore,
                    'ticker': stock.ticker,
                    'note': 'Dividende versé au Compte Business.',
                    'created_at_ms': atMs,
                  });
              } else {
                session.cash += amountMinor;
              }
            }
            dividendRows.add({
              'ticker': stock.ticker,
              'amount_minor': amountMinor,
              'capped_minor': grossDividend - amountMinor,
              'created_at': atMs,
              'tick': tick,
            });
            if (amountMinor > 0) {
              taxableDividendEvents.add((
                source: isSealed ? TaxSource.holding : TaxSource.stocks,
                reference:
                    '${isSealed ? 'holding' : 'stocks'}-dividend:${stock.ticker}:$tick',
                description: isSealed
                    ? 'Dividende reçu par la Holding sur ${stock.ticker}'
                    : 'Dividende reçu sur ${stock.ticker}',
                amountMinor: amountMinor,
                atMs: atMs,
              ));
            }
            // Un droit né puis payé pendant ce rejeu n'a jamais été stocké.
            if (!createdEntitlements.remove(key)) {
              paidStoredEntitlements.add(entitlement);
            }
          }
          // Détachement : le cours et la valeur baissent mécaniquement.
          final exDividendMinor =
              entitlement?.perShareMinor ??
              (yieldBps > 0
                  ? exDividendAdjuster.dividendPerShareMinor(oldPrice, yieldBps)
                  : 0);
          if (exDividendMinor > 0) {
            newPrice = exDividendAdjuster.adjustByDividend(
              newPrice,
              exDividendMinor,
            );
            state.fundamentalMinor = exDividendAdjuster.adjustByDividend(
              state.fundamentalMinor,
              exDividendMinor,
            );
          }
        }
        state.priceMinor = newPrice;
        engine.updateAverages(state);
        oldPrices[stock.ticker] = oldPrice;
      }
      if (holdingNextEventAtMs > 0 && atMs >= holdingNextEventAtMs) {
        sealedTickers.addAll(
          await holdingDao.advanceMarketTick(txn, session, atMs),
        );
        await refreshHoldingSchedule();
      }
      for (final stock in catalog) {
        final asset = session.assets[stock.ticker]!;
        final newPrice = asset.state.priceMinor;
        final oldPrice = oldPrices[stock.ticker]!;
        final orders = ordersByTicker[stock.ticker];
        if (orders != null) {
          for (final order in orders) {
            session.match(order, atMs);
          }
        }
        for (final resolution in _resolutions) {
          _updateCandle(
            touched: touchedCandles,
            candles: candles,
            stock: stock,
            resolution: resolution,
            tick: tick,
            openPrice: oldPrice,
            closePrice: newPrice,
            engine: engine,
            volume:
                engine.tickVolume(stock, context, resolution.ticks) +
                asset.consumedBuy +
                asset.consumedSell,
          );
        }
      }
    }

    final batch = txn.batch();
    session.persist(batch, updatedAt, allAssets: true);
    for (final write in touchedCandles.values) {
      final candle = write.candle;
      final values = <String, Object?>{
        'high_minor': candle.highMinor,
        'low_minor': candle.lowMinor,
        'close_minor': candle.closeMinor,
        'volume': candle.volume,
      };
      if (write.isNew) {
        batch.insert('stock_candles', {
          'ticker': write.ticker,
          'timeframe': write.timeframe,
          'bucket_start_tick': candle.bucketStartTick,
          'open_minor': candle.openMinor,
          ...values,
        });
      } else {
        batch.update(
          'stock_candles',
          values,
          where: 'ticker = ? AND timeframe = ? AND bucket_start_tick = ?',
          whereArgs: [write.ticker, write.timeframe, candle.bucketStartTick],
        );
      }
    }
    for (final row in dividendRows) {
      batch.insert('stock_dividend_ledger', row);
    }
    if (holdingState != null && holdingDividendMinor > BigInt.zero) {
      final dividendState = holdingState!;
      final businessRows = await txn.query(
        'bank_accounts',
        columns: const ['balance_minor'],
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountBusiness],
        limit: 1,
      );
      if (businessRows.isEmpty) {
        throw StateError('Compte Business introuvable pour le dividende.');
      }
      batch.update('holding_state', {
        'cash_minor': dividendState['cash_minor']! as int,
        'dividends_total_minor': _sqliteInt(
          BigInt.from(dividendState['dividends_total_minor']! as int) +
              holdingDividendMinor,
        ),
        'updated_at_ms': updatedAt,
      }, where: 'id = 1');
      batch.update(
        'bank_accounts',
        {
          'balance_minor': _sqliteInt(
            BigInt.from(businessRows.single['balance_minor']! as int) +
                businessDividendMinor,
          ),
        },
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountBusiness],
      );
      for (final row in holdingLedgerRows) {
        batch.insert('holding_ledger', row);
      }
    }
    for (final row in eventRows) {
      batch.insert('stock_events_ledger', row);
    }
    for (final paid in paidStoredEntitlements) {
      batch.delete(
        'stock_dividend_entitlements',
        where: 'ticker = ? AND pay_tick = ?',
        whereArgs: [paid.ticker, paid.payTick],
      );
    }
    for (final key in createdEntitlements) {
      final entitlement = entitlements[key]!;
      batch.insert('stock_dividend_entitlements', {
        'ticker': entitlement.ticker,
        'pay_tick': entitlement.payTick,
        'shares': entitlement.shares,
        'per_share_minor': entitlement.perShareMinor,
      });
    }
    final newCurrentTick = currentTick + ticks;
    batch.update('game_profile', {
      'current_tick': newCurrentTick,
    }, where: 'id = 1');
    batch.insert(
      'stock_macro_state',
      session.macroRow(updatedAt),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    for (final resolution in _resolutions) {
      final periodTicks = _periodTicks(resolution);
      final bucketStart = _bucketStart(newCurrentTick, periodTicks);
      final oldestRetained =
          bucketStart - (_retention(config, resolution) - 1) * periodTicks;
      batch.delete(
        'stock_candles',
        where: 'timeframe = ? AND bucket_start_tick < ?',
        whereArgs: [resolution.name, oldestRetained],
      );
    }
    await batch.commit(noResult: true);
    for (final event in [...session.taxableEvents, ...taxableDividendEvents]) {
      await TaxService.recordTaxableEvent(
        txn,
        source: event.source,
        reference: event.reference,
        description: event.description,
        amountMinor: event.amountMinor,
        atMs: event.atMs,
      );
    }
  }

  void _updateCandle({
    required Map<String, _CandleWrite> touched,
    required Map<String, _CandleState> candles,
    required StockDefinition stock,
    required _CandleResolution resolution,
    required int tick,
    required int openPrice,
    required int closePrice,
    required MarketEngine engine,
    required int volume,
  }) {
    final key = _candleKey(stock.ticker, resolution.name);
    final bucketStart = _bucketStart(tick, _periodTicks(resolution));
    var candle = candles[key];
    final isNew = candle == null || candle.bucketStartTick != bucketStart;
    if (isNew) {
      final wickBps = engine.wickBps(stock, tick, resolution.ticks);
      final top = openPrice > closePrice ? openPrice : closePrice;
      final bottom = openPrice < closePrice ? openPrice : closePrice;
      final low = bottom - mulDiv(bottom, wickBps, 10000);
      candle = candles[key] = _CandleState(
        bucketStartTick: bucketStart,
        openMinor: openPrice,
        highMinor: top + mulDiv(top, wickBps, 10000),
        lowMinor: low < 1 ? 1 : low,
        closeMinor: closePrice,
        volume: volume,
      );
    } else {
      if (closePrice > candle.highMinor) candle.highMinor = closePrice;
      if (closePrice < candle.lowMinor) candle.lowMinor = closePrice;
      candle
        ..closeMinor = closePrice
        ..volume += volume;
    }
    final current = candle;
    touched.putIfAbsent(
      '$key|$bucketStart',
      () => _CandleWrite(
        ticker: stock.ticker,
        timeframe: resolution.name,
        candle: current,
        isNew: isNew,
      ),
    );
  }

  static const _resolutions = <_CandleResolution>[
    _CandleResolution(name: '5m', ticks: 6, retentionKey: '5m'),
    _CandleResolution(name: '1h', ticks: 72, retentionKey: '1h'),
    _CandleResolution(name: '1d', ticks: 1728, retentionKey: '1d'),
  ];

  int _periodTicks(_CandleResolution resolution) => resolution.ticks;

  int _retention(StockMarketConfig config, _CandleResolution resolution) =>
      switch (resolution.retentionKey) {
        '5m' => config.retention5m,
        '1h' => config.retention1h,
        _ => config.retention1d,
      };

  int _resolutionLimit(CandleResolution resolution) => switch (resolution) {
    CandleResolution.fiveMinutes => 288,
    CandleResolution.hourly => 720,
    CandleResolution.daily => 730,
  };

  String _resolutionName(CandleResolution resolution) => switch (resolution) {
    CandleResolution.fiveMinutes => '5m',
    CandleResolution.hourly => '1h',
    CandleResolution.daily => '1d',
  };

  int _bucketStart(int tick, int periodTicks) {
    if (tick <= 0) return 1 - periodTicks;
    return ((tick - 1) ~/ periodTicks) * periodTicks + 1;
  }

  MacroRegime _regimeAt(int worldSeed, int tick, StockMarketConfig config) {
    var epoch = tick ~/ config.macroRegimeTicks;
    if (tick < 0 && tick % config.macroRegimeTicks != 0) epoch--;
    const regimes = [
      MacroRegime.recession,
      MacroRegime.stable,
      MacroRegime.expansion,
      MacroRegime.inflation,
    ];
    final index =
        const DeterministicRandom().next(
          seed: worldSeed,
          ticker: 'macro-regime',
          tick: epoch,
        ) %
        regimes.length;
    return regimes[index];
  }

  String _candleKey(String ticker, String resolution) => '$ticker|$resolution';

  String _entitlementKey(String ticker, int payTick) => '$ticker|$payTick';
}

class AccountTransferDao {
  AccountTransferDao({Future<Database> Function()? databaseProvider})
    : _databaseProvider = databaseProvider ?? (() => AppDatabase.instance);

  final Future<Database> Function() _databaseProvider;

  Future<bool> transfer({
    required String fromAccountId,
    required String toAccountId,
    required int amountMinor,
    required String kind,
  }) async {
    if (amountMinor < 100 ||
        fromAccountId == toAccountId ||
        !const {'deposit', 'withdraw', 'send', 'receive'}.contains(kind)) {
      return false;
    }
    final db = await _databaseProvider();
    return db.transaction((txn) async {
      final rows = await txn.query(
        'bank_accounts',
        columns: const ['id', 'balance_minor'],
        where: 'id IN (?, ?)',
        whereArgs: [fromAccountId, toAccountId],
      );
      if (rows.length != 2) return false;
      final balances = {
        for (final row in rows)
          row['id'] as String: row['balance_minor'] as int,
      };
      final available = balances[fromAccountId];
      if (available == null || available < amountMinor) return false;

      final debited = await txn.rawUpdate(
        'UPDATE bank_accounts SET balance_minor = balance_minor - ? WHERE id = ? AND balance_minor >= ?',
        [amountMinor, fromAccountId, amountMinor],
      );
      if (debited != 1) return false;
      final credited = await txn.rawUpdate(
        'UPDATE bank_accounts SET balance_minor = balance_minor + ? WHERE id = ?',
        [amountMinor, toAccountId],
      );
      if (credited != 1) {
        throw StateError(
          'Le compte destinataire a disparu pendant le virement.',
        );
      }
      await txn.insert('bank_transfers', {
        'from_account_id': fromAccountId,
        'to_account_id': toAccountId,
        'amount_minor': amountMinor,
        'kind': kind,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
      return true;
    });
  }
}

class _CandleState {
  _CandleState({
    required this.bucketStartTick,
    required this.openMinor,
    required this.highMinor,
    required this.lowMinor,
    required this.closeMinor,
    required this.volume,
  });

  final int bucketStartTick;
  final int openMinor;
  int highMinor;
  int lowMinor;
  int closeMinor;
  int volume;
}

class _CandleWrite {
  const _CandleWrite({
    required this.ticker,
    required this.timeframe,
    required this.candle,
    required this.isNew,
  });

  final String ticker;
  final String timeframe;
  final _CandleState candle;
  final bool isNew;
}

class _DividendEntitlement {
  const _DividendEntitlement({
    required this.ticker,
    required this.payTick,
    required this.shares,
    required this.perShareMinor,
  });

  final String ticker;
  final int payTick;
  final int shares;
  final int perShareMinor;
}

class _CandleResolution {
  const _CandleResolution({
    required this.name,
    required this.ticks,
    required this.retentionKey,
  });

  final String name;
  final int ticks;
  final String retentionKey;
}
