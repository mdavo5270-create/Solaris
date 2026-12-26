// Copie figée du rattrapage tick par tick d'avant optimisation (commit
// 1d3e4d6). Sert uniquement de référence au test miroir : ne pas modifier.
import 'package:solaris/core/database/database_constants.dart';
import 'package:solaris/core/engine/offline_calculator.dart';
import 'package:solaris/features/investissement/bourse/catalog/stock_definition.dart';
import 'package:solaris/features/investissement/bourse/rules/dividends/dividend_schedule.dart';
import 'package:solaris/features/investissement/bourse/rules/dividends/ex_dividend_adjuster.dart';
import 'package:solaris/features/investissement/bourse/rules/pricing/deterministic_random.dart';
import 'package:solaris/features/investissement/bourse/rules/pricing/price_pipeline.dart';
import 'package:solaris/features/investissement/bourse/rules/pricing/stock_market_config.dart';
import 'package:solaris/features/wallet/rules/wallet_card_rules.dart';
import 'package:sqflite/sqflite.dart';

class ReferenceCatchUp {
  ReferenceCatchUp(this._database);

  final Database _database;

  Future<Database> get _db async => _database;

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
      final worldSeed = profile['world_seed'] as int;
      final currentTick = profile['current_tick'] as int;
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
        worldSeed: worldSeed,
        currentTick: currentTick,
        ticks: advancedTicks,
        updatedAt: nextTickAt.millisecondsSinceEpoch,
      );
      await txn.update('game_profile', {
        'current_tick': currentTick + advancedTicks,
        'last_tick_at': nextTickAt.millisecondsSinceEpoch,
      }, where: 'id = 1');
    });
    return advancedTicks;
  }

  Future<void> _advanceTicks(
    Transaction txn, {
    required List<StockDefinition> catalog,
    required StockMarketConfig config,
    required int worldSeed,
    required int currentTick,
    required int ticks,
    required int updatedAt,
  }) async {
    final statesRows = await txn.query('market_state');
    final states = {
      for (final row in statesRows)
        row['ticker'] as String: _MarketState(
          priceMinor: row['price_minor'] as int,
          availableShares: row['available_shares'] as int,
          floatShares: row['float_shares'] as int,
        ),
    };
    final positionRows = await txn.query('stock_positions');
    final positions = {
      for (final row in positionRows)
        row['ticker'] as String: row['quantity'] as int,
    };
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

    const random = DeterministicRandom();
    final pipeline = PricePipeline(config: config);
    const dividendSchedule = DividendSchedule();
    const exDividendAdjuster = ExDividendAdjuster();
    const ticksPerWriteBatch = 24;
    var batch = txn.batch();
    var dividendTotal = 0;
    final stocksBalanceRows = await txn.query(
      'bank_accounts',
      columns: const ['balance_minor'],
      where: 'id = ?',
      whereArgs: [DatabaseConstants.accountStocks],
      limit: 1,
    );
    if (stocksBalanceRows.isEmpty) {
      throw StateError('Le Compte Titres est introuvable pendant le marché.');
    }
    var stocksBalanceMinor = stocksBalanceRows.single['balance_minor']! as int;
    final profileRows = await txn.query(
      'game_profile',
      columns: const ['active_card_id'],
      where: 'id = 1',
    );
    if (profileRows.isEmpty) {
      throw StateError('Le profil joueur est introuvable pendant le marché.');
    }
    final dividendCapMinor = walletCardEarningsCapMinor(
      profileRows.single['active_card_id']! as String,
    );
    for (var offset = 1; offset <= ticks; offset++) {
      final tick = currentTick + offset;
      for (final stock in catalog) {
        final state = states[stock.ticker];
        if (state == null) {
          throw StateError('État de marché absent : ${stock.ticker}');
        }
        final oldPrice = state.priceMinor;
        var newPrice = pipeline.nextPrice(
          stock: stock,
          currentPriceMinor: oldPrice,
          tick: tick,
          seed: worldSeed,
          regime: _regimeAt(worldSeed, tick, config),
        );
        if (dividendSchedule.isEntitlementTick(tick) &&
            stock.dividendYieldBps > 0) {
          final perShareMinor = exDividendAdjuster.dividendPerShareMinor(
            newPrice,
            stock.dividendYieldBps,
          );
          if (perShareMinor > 0) {
            final shares = positions[stock.ticker] ?? 0;
            if (shares > 0) {
              final entitlement = _DividendEntitlement(
                ticker: stock.ticker,
                payTick: tick + 1,
                shares: shares,
                perShareMinor: perShareMinor,
              );
              entitlements[_entitlementKey(stock.ticker, tick + 1)] =
                  entitlement;
              batch.insert('stock_dividend_entitlements', {
                'ticker': stock.ticker,
                'pay_tick': tick + 1,
                'shares': shares,
                'per_share_minor': perShareMinor,
              });
            }
          }
        }
        final dueEntitlement = dividendSchedule.isPaymentTick(tick)
            ? entitlements[_entitlementKey(stock.ticker, tick)]
            : null;
        if (dividendSchedule.isPaymentTick(tick)) {
          final key = _entitlementKey(stock.ticker, tick);
          final entitlement = entitlements.remove(key);
          if (entitlement != null) {
            final earnedMinor =
                (BigInt.from(entitlement.shares) *
                        BigInt.from(entitlement.perShareMinor))
                    .toInt();
            final amountMinor = allowedEarningsMinor(
              balanceMinor: stocksBalanceMinor + dividendTotal,
              earningsMinor: earnedMinor,
              capMinor: dividendCapMinor,
            );
            if (amountMinor > 0) {
              dividendTotal += amountMinor;
              batch.insert('stock_dividend_ledger', {
                'ticker': stock.ticker,
                'amount_minor': amountMinor,
                'created_at': updatedAt,
                'tick': tick,
              });
            }
            batch.delete(
              'stock_dividend_entitlements',
              where: 'ticker = ? AND pay_tick = ?',
              whereArgs: [stock.ticker, tick],
            );
          }
        }
        if (dividendSchedule.isPaymentTick(tick) &&
            stock.dividendYieldBps > 0) {
          final exDividendMinor =
              dueEntitlement?.perShareMinor ??
              exDividendAdjuster.dividendPerShareMinor(
                oldPrice,
                stock.dividendYieldBps,
              );
          if (exDividendMinor > 0) {
            newPrice = exDividendAdjuster.adjustByDividend(
              newPrice,
              exDividendMinor,
            );
          }
        }
        state.priceMinor = newPrice;
        batch.update(
          'market_state',
          {
            'price_minor': newPrice,
            'tick': tick,
            'seed': worldSeed,
            'updated_at': updatedAt,
          },
          where: 'ticker = ?',
          whereArgs: [stock.ticker],
        );
        for (final resolution in _resolutions) {
          _updateCandle(
            batch: batch,
            candles: candles,
            stock: stock,
            resolution: resolution,
            tick: tick,
            openPrice: oldPrice,
            closePrice: newPrice,
            worldSeed: worldSeed,
            random: random,
          );
        }
      }
      final isBatchComplete =
          offset % ticksPerWriteBatch == 0 || offset == ticks;
      if (isBatchComplete) {
        if (dividendTotal > 0) {
          batch.rawUpdate(
            'UPDATE bank_accounts SET balance_minor = balance_minor + ? WHERE id = ?',
            [dividendTotal, DatabaseConstants.accountStocks],
          );
        }
        await batch.commit(noResult: true);
        stocksBalanceMinor += dividendTotal;
        if (offset < ticks) {
          batch = txn.batch();
          dividendTotal = 0;
        }
      }
    }

    final newCurrentTick = currentTick + ticks;
    await txn.update('game_profile', {
      'current_tick': newCurrentTick,
    }, where: 'id = 1');
    for (final resolution in _resolutions) {
      final periodTicks = _periodTicks(resolution);
      final bucketStart = _bucketStart(newCurrentTick, periodTicks);
      final oldestRetained =
          bucketStart - (_retention(config, resolution) - 1) * periodTicks;
      await txn.delete(
        'stock_candles',
        where: 'timeframe = ? AND bucket_start_tick < ?',
        whereArgs: [resolution.name, oldestRetained],
      );
    }
  }

  void _updateCandle({
    required Batch batch,
    required Map<String, _CandleState> candles,
    required StockDefinition stock,
    required _CandleResolution resolution,
    required int tick,
    required int openPrice,
    required int closePrice,
    required int worldSeed,
    required DeterministicRandom random,
  }) {
    final key = _candleKey(stock.ticker, resolution.name);
    final bucketStart = _bucketStart(tick, _periodTicks(resolution));
    var candle = candles[key];
    if (candle == null || candle.bucketStartTick != bucketStart) {
      final wickBps =
          1 +
          random.next(
                seed: worldSeed,
                ticker: '${stock.ticker}:${resolution.name}:wick',
                tick: tick,
              ) %
              30;
      final top = openPrice > closePrice ? openPrice : closePrice;
      final bottom = openPrice < closePrice ? openPrice : closePrice;
      final volume =
          BigInt.from(stock.floatShares) *
          BigInt.from(
            1 +
                random.next(
                      seed: worldSeed,
                      ticker: '${stock.ticker}:${resolution.name}:volume',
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
      candle = _CandleState(
        bucketStartTick: bucketStart,
        openMinor: openPrice,
        highMinor: (BigInt.from(top) + highAdjustment).toInt(),
        lowMinor: (lowMinor < BigInt.one ? BigInt.one : lowMinor).toInt(),
        closeMinor: closePrice,
        volume: volume < BigInt.one ? 1 : volume.toInt(),
      );
      candles[key] = candle;
      batch.insert('stock_candles', {
        'ticker': stock.ticker,
        'timeframe': resolution.name,
        'bucket_start_tick': bucketStart,
        'open_minor': candle.openMinor,
        'high_minor': candle.highMinor,
        'low_minor': candle.lowMinor,
        'close_minor': candle.closeMinor,
        'volume': candle.volume,
      });
      return;
    }

    candle.highMinor = candle.highMinor > closePrice
        ? candle.highMinor
        : closePrice;
    candle.lowMinor = candle.lowMinor < closePrice
        ? candle.lowMinor
        : closePrice;
    candle.closeMinor = closePrice;
    final volume =
        BigInt.from(stock.floatShares) *
        BigInt.from(
          1 +
              random.next(
                    seed: worldSeed,
                    ticker: '${stock.ticker}:${resolution.name}:volume',
                    tick: tick,
                  ) %
                  10,
        ) ~/
        BigInt.from(100000);
    candle.volume =
        (BigInt.from(candle.volume) +
                (volume < BigInt.one ? BigInt.one : volume))
            .toInt();
    batch.update(
      'stock_candles',
      {
        'high_minor': candle.highMinor,
        'low_minor': candle.lowMinor,
        'close_minor': candle.closeMinor,
        'volume': candle.volume,
      },
      where: 'ticker = ? AND timeframe = ? AND bucket_start_tick = ?',
      whereArgs: [stock.ticker, resolution.name, bucketStart],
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

class _MarketState {
  _MarketState({
    required this.priceMinor,
    required this.availableShares,
    required this.floatShares,
  });

  int priceMinor;
  int availableShares;
  final int floatShares;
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
