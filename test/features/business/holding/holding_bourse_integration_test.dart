import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/database/database_constants.dart';
import 'package:solaris/features/investissement/bourse/contracts/stocks_api.dart';
import 'package:solaris/features/investissement/bourse/contracts/trading_api.dart';
import 'package:solaris/features/investissement/bourse/data/stocks_dao.dart';
import 'package:solaris/features/investissement/bourse/data/trading_dao.dart';
import 'package:solaris/features/investissement/bourse/rules/execution/fill_calculator.dart';
import 'package:solaris/features/investissement/bourse/rules/orders/order_rules.dart';

import '../../investissement/bourse/support/market_fixture.dart';

void main() {
  test('une position scellée bloque les ordres Bourse manuels', () async {
    final catalog = realCatalog();
    final config = realConfig();
    final stock = catalog.first;
    final db = await openMarket(
      catalog: [stock],
      config: config,
      currentTick: 0,
      lastTickAt: DateTime(2025),
      stocksCashMinor: 10_000_000,
    );
    addTearDown(db.close);
    await db.insert('holding_sealed_positions', {
      'ticker': stock.ticker,
      'sealed_at_ms': DateTime(2025).millisecondsSinceEpoch,
    });

    final stocks = StocksDao(databaseProvider: () async => db);
    expect(
      await stocks.buy(stock, 1, FillCalculator(config: config)),
      OrderResult.insufficientAvailableShares,
    );
    expect(
      await stocks.sell(stock, 1, FillCalculator(config: config)),
      OrderResult.insufficientShares,
    );

    final trading = TradingDao(
      catalog: [stock],
      config: config,
      databaseProvider: () async => db,
    );
    for (final side in [OrderSide.buy, OrderSide.sell]) {
      final request = OrderRequest(
        ticker: stock.ticker,
        side: side,
        type: OrderType.market,
        quantity: 1,
      );
      final expected = side == OrderSide.buy
          ? OrderResult.insufficientAvailableShares
          : OrderResult.insufficientShares;
      expect((await trading.preview(request)).error, expected);
      expect(await trading.placeOrder(request), expected);
    }
    expect(
      await db.query(
        'stock_positions',
        columns: const ['quantity'],
        where: 'ticker = ?',
        whereArgs: [stock.ticker],
      ),
      isNotEmpty,
    );
  });

  test(
    'les dividendes scellés sont crédités à Business avec ledger atomique',
    () async {
      final stock = realCatalog().firstWhere(
        (candidate) => candidate.dividendYieldBps > 0,
      );
      final config = realConfig();
      final start = DateTime(2025);
      final db = await openMarket(
        catalog: [stock],
        config: config,
        currentTick: 0,
        lastTickAt: start,
        stocksCashMinor: 0,
      );
      addTearDown(db.close);
      await db.insert('holding_state', {
        'id': 1,
        'name': 'Holding test',
        'current_stage': 5,
        'status': 'active',
        'stage_started_at_ms': start.millisecondsSinceEpoch,
        'stage_ends_at_ms': null,
        'pause_started_at_ms': null,
        'reserved_budget_minor': 0,
        'remaining_reserve_minor': 0,
        'cash_minor': 0,
        'realized_gains_minor': 0,
        'realized_losses_minor': 0,
        'fees_minor': 0,
        'dividends_total_minor': 0,
        'acquisition_cost_minor': 0,
        'created_at_ms': start.millisecondsSinceEpoch,
        'updated_at_ms': start.millisecondsSinceEpoch,
      });
      await db.insert('holding_sealed_positions', {
        'ticker': stock.ticker,
        'sealed_at_ms': start.millisecondsSinceEpoch,
      });

      final advanced = await StocksDao(databaseProvider: () async => db)
          .catchUp(
            [stock],
            config,
            start.add(Duration(seconds: 180 * config.tickSeconds)),
          );
      expect(advanced, 180);
      final businessRows = await db.query(
        'bank_accounts',
        columns: const ['balance_minor'],
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountBusiness],
      );
      final stateRows = await db.query('holding_state');
      final ledger = await db.query('holding_ledger', orderBy: 'id');
      expect(businessRows, isNotEmpty);
      expect(businessRows.single['balance_minor'], greaterThan(0));
      expect(stateRows.single['cash_minor'], 0);
      expect(stateRows.single['dividends_total_minor'], greaterThan(0));
      expect(ledger.map((row) => row['event_type']), [
        'dividend_received',
        'dividend_paid_to_business',
      ]);
    },
  );
}
