import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;
import 'package:solaris/core/database/database_constants.dart';
import 'package:solaris/core/database/migrations/database_migration_v1.dart';
import 'package:solaris/core/database/migrations/database_migration_v12.dart';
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
import 'package:solaris/core/database/migrations/database_migration_v13.dart';
import 'package:solaris/core/database/migrations/database_migration_v14.dart';
import 'package:solaris/core/database/migrations/database_migration_v15.dart';
import 'package:solaris/core/database/migrations/database_migration_v16.dart';
import 'package:solaris/core/database/migrations/database_migration_v17.dart';
import 'package:solaris/core/database/seeds/initial_data.dart';
import 'package:solaris/features/business/holding/rules/holding_config.dart';
import 'package:solaris/features/investissement/bourse/catalog/stock_definition.dart';
import 'package:solaris/features/investissement/bourse/contracts/stocks_api.dart';
import 'package:solaris/features/investissement/bourse/data/stocks_dao.dart';
import 'package:solaris/features/investissement/bourse/data/stocks_repository_impl.dart';
import 'package:solaris/features/investissement/bourse/rules/dividends/dividend_schedule.dart';
import 'package:solaris/features/investissement/bourse/rules/dividends/ex_dividend_adjuster.dart';
import 'package:solaris/features/investissement/bourse/rules/execution/fill_calculator.dart';
import 'package:solaris/features/investissement/bourse/rules/pricing/stock_market_config.dart';

void main() {
  late Database database;
  late StocksDao dao;
  late AccountTransferDao transfers;
  const stock = StockDefinition(
    ticker: 'TEST',
    name: 'Société test',
    sector: 'Technologie',
    initialPriceMinor: 1000000,
    totalShares: 2000,
    floatShares: 1000,
    dividendYieldBps: 1000,
    betaBps: 100,
    volatility: MarketVolatility.low,
    growth: false,
  );
  const config = StockMarketConfig(
    initialHistoryDays: 2,
    retention5m: 3,
    retention1h: 3,
    retention1d: 2,
  );

  setUpAll(() {
    ffi.sqfliteFfiInit();
    databaseFactory = ffi.databaseFactoryFfi;
  });

  setUp(() async {
    database = await openDatabase(
      inMemoryDatabasePath,
      version: DatabaseConstants.dbVersion,
      singleInstance: false,
      onCreate: (db, _) async {
        for (final statement in DatabaseMigrationV1.statements) {
          await db.execute(statement);
        }
        for (final statement in DatabaseMigrationV2.statements) {
          await db.execute(statement);
        }
        for (final statement in DatabaseMigrationV3.statements) {
          await db.execute(statement);
        }
        for (final statement in DatabaseMigrationV4.statements) {
          await db.execute(statement);
        }
        for (final statement in DatabaseMigrationV5.statements) {
          await db.execute(statement);
        }
        for (final statement in DatabaseMigrationV6.statements) {
          await db.execute(statement);
        }
        for (final statement in DatabaseMigrationV7.statements) {
          await db.execute(statement);
        }
        for (final statement in DatabaseMigrationV8.statements) {
          await db.execute(statement);
        }
        for (final statement in DatabaseMigrationV9.statements) {
          await db.execute(statement);
        }
        for (final statement in DatabaseMigrationV10.statements) {
          await db.execute(statement);
        }
        for (final statement in DatabaseMigrationV11.statements) {
          await db.execute(statement);
        }
        for (final statement in DatabaseMigrationV12.statements) {
          await db.execute(statement);
        }
        for (final statement in DatabaseMigrationV13.statements) {
          await db.execute(statement);
        }
        for (final statement in DatabaseMigrationV14.statements) {
          await db.execute(statement);
        }
        for (final statement in DatabaseMigrationV15.statements) {
          await db.execute(statement);
        }
        for (final statement in DatabaseMigrationV16.statements) {
          await db.execute(statement);
        }
        for (final statement in DatabaseMigrationV17.statements) {
          await db.execute(statement);
        }
      },
    );
    await InitialData.seedIfNeeded(database);
    Future<Database> provideDatabase() async => database;
    dao = StocksDao(databaseProvider: provideDatabase);
    transfers = AccountTransferDao(databaseProvider: provideDatabase);
  });

  tearDown(() => database.close());

  test('seeds short history first and fills longer charts on demand', () async {
    await dao.initializeMarket([stock], config);

    expect(
      await database.query(
        'stock_candles',
        where: 'ticker = ? AND timeframe = ?',
        whereArgs: [stock.ticker, '5m'],
      ),
      hasLength(config.retention5m),
    );
    expect(
      await database.query(
        'stock_candles',
        where: 'ticker = ? AND timeframe = ?',
        whereArgs: [stock.ticker, '1h'],
      ),
      isEmpty,
    );
    expect(
      await dao.getFirstCandleClosePrices('5m'),
      containsPair(stock.ticker, isA<int>()),
    );

    await dao.ensureCandleHistory(stock, config, CandleResolution.hourly);
    expect(
      await database.query(
        'stock_candles',
        where: 'ticker = ? AND timeframe = ?',
        whereArgs: [stock.ticker, '1h'],
      ),
      hasLength(config.retention1h),
    );
  });

  test(
    'la variation 24 h utilise la bougie la plus proche du tick cible',
    () async {
      const quoteConfig = StockMarketConfig(
        tickSeconds: 60,
        initialHistoryDays: 2,
        retention5m: 288,
        retention1h: 3,
        retention1d: 2,
      );
      await dao.initializeMarket([stock], quoteConfig);
      await database.update('game_profile', {
        'current_tick': 5000,
      }, where: 'id = 1');
      await database.update(
        'market_state',
        {'price_minor': 2000000, 'tick': 5000},
        where: 'ticker = ?',
        whereArgs: [stock.ticker],
      );
      await database.delete(
        'stock_candles',
        where: "ticker = ? AND timeframe = '5m'",
        whereArgs: [stock.ticker],
      );
      for (final (tick, close) in [
        (1000, 500000),
        (3558, 1000000),
        (3562, 1500000),
        (4900, 1900000),
      ]) {
        await database.insert('stock_candles', {
          'ticker': stock.ticker,
          'timeframe': '5m',
          'bucket_start_tick': tick,
          'open_minor': close,
          'high_minor': close,
          'low_minor': close,
          'close_minor': close,
          'volume': 1,
        });
      }

      final quote = (await StocksRepositoryImpl(
        catalog: [stock],
        config: quoteConfig,
        dao: dao,
      ).getQuotes()).single;

      expect(quote.change24hBps, 10000);
    },
  );

  test(
    'la variation 24 h reprend la bougie la plus ancienne si récente',
    () async {
      const quoteConfig = StockMarketConfig(
        tickSeconds: 60,
        initialHistoryDays: 2,
        retention5m: 288,
        retention1h: 3,
        retention1d: 2,
      );
      await dao.initializeMarket([stock], quoteConfig);
      await database.update('game_profile', {
        'current_tick': 500,
      }, where: 'id = 1');
      await database.update(
        'market_state',
        {'price_minor': 2000000, 'tick': 500},
        where: 'ticker = ?',
        whereArgs: [stock.ticker],
      );
      await database.delete(
        'stock_candles',
        where: "ticker = ? AND timeframe = '5m'",
        whereArgs: [stock.ticker],
      );
      for (final (tick, close) in [
        (1, 1000000),
        (250, 1500000),
        (500, 1900000),
      ]) {
        await database.insert('stock_candles', {
          'ticker': stock.ticker,
          'timeframe': '5m',
          'bucket_start_tick': tick,
          'open_minor': close,
          'high_minor': close,
          'low_minor': close,
          'close_minor': close,
          'volume': 1,
        });
      }

      final quote = (await StocksRepositoryImpl(
        catalog: [stock],
        config: quoteConfig,
        dao: dao,
      ).getQuotes()).single;

      expect(quote.change24hBps, 10000);
    },
  );

  test(
    'les règles de dividende déterminent le paiement et le prix ex-dividende',
    () {
      const schedule = DividendSchedule();
      const adjuster = ExDividendAdjuster();

      expect(schedule.isEntitlementTick(179), isTrue);
      expect(schedule.isPaymentTick(180), isTrue);
      expect(schedule.isPaymentTick(179), isFalse);
      expect(adjuster.dividendPerShareMinor(1000000, 1000), 25000);
      expect(adjuster.adjustByDividend(1000000, 25000), 975000);
      expect(adjuster.adjustByDividend(100, 1000), 1);
    },
  );

  test('persists and removes stock favorites in SQLite', () async {
    expect(await dao.isFavorite(stock.ticker), isFalse);

    await dao.setFavorite(stock.ticker, true);
    expect(await dao.isFavorite(stock.ticker), isTrue);

    await dao.setFavorite(stock.ticker, false);
    expect(await dao.isFavorite(stock.ticker), isFalse);
  });

  test('catch-up keeps all ticks across batched market writes', () async {
    const catchUpConfig = StockMarketConfig(
      tickSeconds: 1,
      offlineCatchUpMaxTicks: 26,
      initialHistoryDays: 2,
      retention5m: 288,
      retention1h: 720,
      retention1d: 730,
    );
    final now = DateTime.now();
    await dao.initializeMarket([stock], catchUpConfig);
    await database.update('game_profile', {
      'current_tick': 0,
      'last_tick_at': now
          .subtract(const Duration(seconds: 26))
          .millisecondsSinceEpoch,
    }, where: 'id = 1');
    await database.update(
      'market_state',
      {'tick': 0},
      where: 'ticker = ?',
      whereArgs: [stock.ticker],
    );

    expect(await dao.catchUp([stock], catchUpConfig, now), 26);
    final market = (await database.query(
      'market_state',
      where: 'ticker = ?',
      whereArgs: [stock.ticker],
    )).single;
    final latestCandle = (await database.query(
      'stock_candles',
      where: 'ticker = ? AND timeframe = ?',
      whereArgs: [stock.ticker, '5m'],
      orderBy: 'bucket_start_tick DESC',
      limit: 1,
    )).single;
    expect(market['tick'], 26);
    expect(
      (await database.query(
        'game_profile',
        columns: const ['current_tick'],
      )).single['current_tick'],
      26,
    );
    expect(latestCandle['bucket_start_tick'], 25);
    expect(latestCandle['close_minor'], market['price_minor']);
  });

  test(
    'transfers and stock orders are atomic and enforce available shares',
    () async {
      expect(
        await transfers.transfer(
          fromAccountId: DatabaseConstants.accountChecking,
          toAccountId: DatabaseConstants.accountStocks,
          amountMinor: 10000000,
          kind: 'deposit',
        ),
        isTrue,
      );

      await dao.initializeMarket([stock], config);
      final buy = await dao.buy(stock, 3, const FillCalculator());
      expect(buy, OrderResult.filled);
      final firstBalance = await dao.getCashMinor(
        DatabaseConstants.accountStocks,
      );
      expect(firstBalance, lessThan(10000000));
      expect((await dao.getPositionRow(stock.ticker))?['quantity'], 3);

      const ampleBalance = 1000000000000;
      await database.update(
        'bank_accounts',
        {'balance_minor': ampleBalance},
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountStocks],
      );
      expect(
        await dao.buy(stock, 1000, const FillCalculator()),
        OrderResult.insufficientAvailableShares,
      );
      expect(
        await dao.getCashMinor(DatabaseConstants.accountStocks),
        ampleBalance,
      );
      await database.update(
        'bank_accounts',
        {'balance_minor': firstBalance},
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountStocks],
      );
      expect(
        await dao.sell(stock, 4, const FillCalculator()),
        OrderResult.insufficientShares,
      );

      await database.update(
        'stock_positions',
        {'average_cost_minor': 1},
        where: 'ticker = ?',
        whereArgs: [stock.ticker],
      );
      expect(
        await dao.sell(stock, 2, const FillCalculator()),
        OrderResult.filled,
      );
      expect(
        await database.query(
          'taxable_income_events',
          where: 'source = ?',
          whereArgs: ['stocks'],
        ),
        isNotEmpty,
      );
      expect((await dao.getPositionRow(stock.ticker))?['quantity'], 1);
      await database.update(
        'bank_accounts',
        {'balance_minor': 0},
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountStocks],
      );
      expect(
        await dao.buy(stock, 1, const FillCalculator()),
        OrderResult.insufficientFunds,
      );
      final ledger = await database.query('stock_ledger', orderBy: 'id ASC');
      expect(ledger.map((row) => row['side']).toList(), ['buy', 'sell']);
      expect(ledger.every((row) => row['fees_minor'] is int), isTrue);

      expect(
        () => database.update('stock_ledger', {'quantity': 1}),
        throwsA(isA<DatabaseException>()),
      );
      expect(
        () => database.delete('bank_transfers'),
        throwsA(isA<DatabaseException>()),
      );
    },
  );

  test(
    'offline ticks pay dividends once and do not reverse the clock',
    () async {
      final now = DateTime.now();
      await InitialData.seedIfNeeded(database);
      await transfers.transfer(
        fromAccountId: DatabaseConstants.accountChecking,
        toAccountId: DatabaseConstants.accountStocks,
        amountMinor: 10000000,
        kind: 'deposit',
      );
      await dao.initializeMarket([stock], config);
      expect(
        await dao.buy(stock, 3, const FillCalculator()),
        OrderResult.filled,
      );
      await database.update('game_profile', {
        'current_tick': 178,
        'last_tick_at': now
            .subtract(const Duration(seconds: 100))
            .millisecondsSinceEpoch,
      }, where: 'id = 1');
      await database.update(
        'market_state',
        {'tick': 178},
        where: 'ticker = ?',
        whereArgs: [stock.ticker],
      );

      expect(await dao.catchUp([stock], config, now), 2);
      final credits = await database.query('stock_dividend_ledger');
      expect(credits, hasLength(1));
      expect(credits.single['tick'], 180);
      expect(credits.single['amount_minor'], greaterThan(0));
      final paidBalance = await dao.getCashMinor(
        DatabaseConstants.accountStocks,
      );
      expect(await dao.catchUp([stock], config, now), 0);
      expect(
        await dao.getCashMinor(DatabaseConstants.accountStocks),
        paidBalance,
      );
      expect(
        await dao.catchUp(
          [stock],
          config,
          now.subtract(const Duration(seconds: 1)),
        ),
        0,
      );
    },
  );

  test(
    'journalise la part de dividende perdue au plafond de la carte',
    () async {
      final now = DateTime.now();
      await InitialData.seedIfNeeded(database);
      await dao.initializeMarket([stock], config);
      await database.update('game_profile', {
        'active_card_id': 'base',
        'current_tick': 178,
        'last_tick_at': now
            .subtract(Duration(seconds: config.tickSeconds * 2))
            .millisecondsSinceEpoch,
      }, where: 'id = 1');
      await database.update(
        'market_state',
        {'tick': 178},
        where: 'ticker = ?',
        whereArgs: [stock.ticker],
      );
      await database.update(
        'bank_accounts',
        {'balance_minor': 9999999},
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountStocks],
      );
      await database.insert('stock_dividend_entitlements', {
        'ticker': stock.ticker,
        'pay_tick': 180,
        'shares': 10,
        'per_share_minor': 50000,
      });

      expect(await dao.catchUp([stock], config, now), 2);

      final dividend = (await database.query(
        'stock_dividend_ledger',
        where: 'ticker = ?',
        whereArgs: [stock.ticker],
      )).single;
      expect(dividend['amount_minor'], 1);
      expect(dividend['capped_minor'], 499999);
      expect(await dao.getCashMinor(DatabaseConstants.accountStocks), 10000000);
    },
  );

  test(
    'le rattrapage scelle une cible au cours du tick de son échéance',
    () async {
      final start = DateTime.utc(2027, 1, 1);
      final deadlineMs =
          HoldingConfig.stageDurationMs(0) ~/ HoldingConfig.topCount;
      final catchUpAt = start.add(
        Duration(milliseconds: deadlineMs + config.tickSeconds * 1000),
      );
      await InitialData.seedIfNeeded(database);
      await dao.initializeMarket([stock], config);
      await database.update('game_profile', {
        'current_tick': 0,
        'last_tick_at': start.millisecondsSinceEpoch,
      }, where: 'id = 1');
      await database.update(
        'market_state',
        {'tick': 0, 'updated_at': start.millisecondsSinceEpoch},
        where: 'ticker = ?',
        whereArgs: [stock.ticker],
      );
      await database.insert('holding_state', {
        'id': 1,
        'name': 'Test Holding',
        'current_stage': 0,
        'status': 'en_cours',
        'stage_started_at_ms': start.millisecondsSinceEpoch,
        'stage_ends_at_ms':
            start.millisecondsSinceEpoch + HoldingConfig.stageDurationMs(0),
        'pause_started_at_ms': null,
        'reserved_budget_minor': 10000000000,
        'remaining_reserve_minor': 10000000000,
        'cash_minor': 0,
        'realized_gains_minor': 0,
        'realized_losses_minor': 0,
        'fees_minor': 0,
        'dividends_total_minor': 0,
        'acquisition_cost_minor': 0,
        'created_at_ms': start.millisecondsSinceEpoch,
        'updated_at_ms': start.millisecondsSinceEpoch,
      });
      await database.insert('holding_targets', {
        'ticker': stock.ticker,
        'rank': 1,
        'total_shares': stock.totalShares,
        'float_shares': stock.floatShares,
        'min_required_shares': 1,
        'already_owned_shares': 0,
        'ref_price_minor': stock.initialPriceMinor,
        'acquired_cost_minor': 0,
        'status': 'en_attente',
        'sealed_at_ms': null,
      });

      await dao.catchUp([stock], config, catchUpAt);

      final target = (await database.query(
        'holding_targets',
        where: 'ticker = ?',
        whereArgs: [stock.ticker],
      )).single;
      final acquisition = (await database.query(
        'stock_ledger',
        where: "ticker = ? AND side = 'buy'",
        whereArgs: [stock.ticker],
      )).single;
      expect(target['status'], 'scelle');
      expect(acquisition['price_minor'], await dao.getPriceMinor(stock.ticker));
      expect(acquisition['quantity'], stock.floatShares);
    },
  );
}
