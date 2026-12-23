import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;
import 'package:solaris/core/database/database_constants.dart';
import 'package:solaris/core/database/migrations/database_migration_v1.dart';
import 'package:solaris/core/database/migrations/database_migration_v2.dart';
import 'package:solaris/core/database/migrations/database_migration_v3.dart';
import 'package:solaris/core/database/migrations/database_migration_v4.dart';
import 'package:solaris/core/database/seeds/initial_data.dart';
import 'package:solaris/features/investissement/bourse/catalog/stock_definition.dart';
import 'package:solaris/features/investissement/bourse/contracts/stocks_api.dart';
import 'package:solaris/features/investissement/bourse/data/stocks_dao.dart';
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

      expect(
        await dao.sell(stock, 2, const FillCalculator()),
        OrderResult.filled,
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
}
