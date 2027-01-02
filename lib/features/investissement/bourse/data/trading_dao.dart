import 'package:sqflite/sqflite.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/daos/business_dao.dart';
import '../catalog/stock_definition.dart';
import '../contracts/stocks_api.dart';
import '../contracts/trading_api.dart';
import '../rules/analysis/indicators.dart';
import '../rules/execution/fill_calculator.dart';
import '../rules/market/macro_model.dart';
import '../rules/market/market_session.dart';
import '../rules/market/order_book.dart';
import '../rules/orders/order_rules.dart';
import '../rules/pricing/stock_market_config.dart';
import 'market_session.dart';
import '../../../profil/taxes/application/tax_service.dart';

class TradingDao implements TradingApi {
  TradingDao({
    required this.catalog,
    required this.config,
    Future<Database> Function()? databaseProvider,
    int Function()? clock,
  }) : _database = databaseProvider ?? (() => AppDatabase.instance),
       _now = clock ?? (() => DateTime.now().millisecondsSinceEpoch);

  final List<StockDefinition> catalog;
  final StockMarketConfig config;
  final Future<Database> Function() _database;
  final int Function() _now;

  StockDefinition _stock(String ticker) =>
      catalog.firstWhere((s) => s.ticker == ticker);

  Future<T> _session<T>(
    String ticker,
    Future<T> Function(Transaction txn, MarketSession session) action,
  ) async {
    final db = await _database();
    return db.transaction((txn) async {
      final session = await MarketSession.load(
        txn,
        catalog: [_stock(ticker)],
        config: config,
      );
      return action(txn, session);
    });
  }

  OrderResult? _validate(MarketSession s, OrderRequest r) {
    if (r.quantity <= 0) return OrderResult.invalidQuantity;
    final price = s.asset(r.ticker).state.priceMinor;
    switch (r.type) {
      case OrderType.market:
        break;
      case OrderType.limit:
        if ((r.limitMinor ?? 0) <= 0) return OrderResult.invalidPrice;
      case OrderType.stopLoss:
        // Protection à la vente seulement, sous le cours actuel.
        if (r.side != OrderSide.sell ||
            (r.stopMinor ?? 0) <= 0 ||
            r.stopMinor! >= price) {
          return OrderResult.invalidPrice;
        }
      case OrderType.takeProfit:
        if (r.side != OrderSide.sell || (r.stopMinor ?? 0) <= price) {
          return OrderResult.invalidPrice;
        }
    }
    // Garde-fou contre les montants qui dépasseraient les entiers sûrs.
    final reference = r.limitMinor ?? r.stopMinor ?? price;
    if (BigInt.from(reference) * BigInt.from(r.quantity) >
        BigInt.from(1) << 50) {
      return OrderResult.invalidQuantity;
    }
    if (r.side == OrderSide.sell) {
      return r.quantity > s.freeShares(r.ticker)
          ? OrderResult.insufficientShares
          : null;
    }
    if (r.quantity > s.asset(r.ticker).available) {
      return OrderResult.insufficientAvailableShares;
    }
    final cost = r.type == OrderType.limit
        ? OrderRules.buyReserve(r.quantity, r.limitMinor!, config)
        : s.quoteBuy(r.ticker, r.quantity).totalMinor;
    return cost > s.cash ? OrderResult.insufficientFunds : null;
  }

  @override
  Future<OrderPreview> preview(OrderRequest r) => _session(r.ticker, (
    txn,
    session,
  ) async {
    if (await const BusinessDao().isHoldingTickerSealed(txn, r.ticker)) {
      return OrderPreview(
        error: r.side == OrderSide.buy
            ? OrderResult.insufficientAvailableShares
            : OrderResult.insufficientShares,
      );
    }
    if (r.quantity <= 0 ||
        BigInt.from(session.asset(r.ticker).state.priceMinor) *
                BigInt.from(r.quantity) >
            BigInt.from(1) << 50) {
      return const OrderPreview(error: OrderResult.invalidQuantity);
    }
    final error = _validate(session, r);
    final price = session.asset(r.ticker).state.priceMinor;
    final buy = r.side == OrderSide.buy;
    final reference = switch (r.type) {
      OrderType.market => null,
      OrderType.limit => r.limitMinor,
      _ => r.stopMinor,
    };
    if (r.type != OrderType.market && (reference ?? 0) <= 0) {
      return OrderPreview(error: error);
    }
    if (reference != null &&
        BigInt.from(reference) * BigInt.from(r.quantity) >
            BigInt.from(1) << 50) {
      return const OrderPreview(error: OrderResult.invalidQuantity);
    }
    final FillResult? fill = r.type == OrderType.market
        ? (buy
              ? session.quoteBuy(r.ticker, r.quantity)
              : session.quoteSell(r.ticker, r.quantity))
        : null;
    final subtotal = fill?.grossMinor ?? reference! * r.quantity;
    final fees = fill?.feesMinor ?? OrderRules.fees(subtotal, config);
    final total = buy ? subtotal + fees : (subtotal - fees).clamp(0, subtotal);
    final cappedProfitLossMinor = buy
        ? 0
        : session.cappedProfitLossMinor(
            ticker: r.ticker,
            quantity: r.quantity,
            netProceedsMinor: total,
          );
    return OrderPreview(
      subtotalMinor: subtotal,
      feesMinor: fees,
      slippageMinor: fill == null ? 0 : (subtotal - price * r.quantity).abs(),
      reservedCashMinor: buy && r.type == OrderType.limit ? total : 0,
      reservedShares: !buy && r.type != OrderType.market ? r.quantity : 0,
      totalMinor: total,
      cappedProfitLossMinor: cappedProfitLossMinor,
      error: error,
    );
  });

  @override
  Future<int> maxQuantity(OrderRequest r, {int? budgetMinor}) =>
      _session(r.ticker, (txn, session) async {
        if (await const BusinessDao().isHoldingTickerSealed(txn, r.ticker)) {
          return 0;
        }
        if (r.side == OrderSide.sell) {
          final free = session.freeShares(r.ticker);
          return free < 0 ? 0 : free;
        }
        final budget = budgetMinor == null || budgetMinor > session.cash
            ? session.cash
            : budgetMinor;
        if (r.type != OrderType.limit) return session.maxBuy(r.ticker, budget);
        final limit = r.limitMinor ?? 0;
        if (limit <= 0) return 0;
        var low = 0;
        var high = budget ~/ limit;
        final available = session.asset(r.ticker).available;
        if (high > available) high = available;
        while (low < high) {
          final middle = low + (high - low + 1) ~/ 2;
          if (OrderRules.buyReserve(middle, limit, config) <= budget) {
            low = middle;
          } else {
            high = middle - 1;
          }
        }
        return low;
      });

  @override
  Future<OrderResult> placeOrder(OrderRequest r) => _session(r.ticker, (
    txn,
    session,
  ) async {
    final now = _now();
    final sealed = await const BusinessDao().isHoldingTickerSealed(
      txn,
      r.ticker,
    );
    final error = sealed
        ? (r.side == OrderSide.buy
              ? OrderResult.insufficientAvailableShares
              : OrderResult.insufficientShares)
        : _validate(session, r);
    final order = LiveOrder(
      ticker: r.ticker,
      side: r.side,
      type: r.type,
      tif: r.tif,
      quantity: r.quantity < 1 ? 1 : r.quantity,
      limitMinor: r.type == OrderType.limit ? r.limitMinor : null,
      stopMinor: r.type == OrderType.stopLoss || r.type == OrderType.takeProfit
          ? r.stopMinor
          : null,
      createdTick: session.tick,
      expiresTick: r.tif == TimeInForce.day
          ? session.tick + session.engine.ticksPerDay
          : null,
      updatedAtMs: now,
    );
    if (error != null) {
      // Les refus sont conservés dans l'historique.
      order
        ..status = OrderStatus.rejected
        ..failReason = error.name;
      await txn.insert('stock_orders', order.toRow());
      return error;
    }
    var result = OrderResult.placed;
    if (r.type == OrderType.market) {
      order.status = OrderStatus.filled;
      result = r.side == OrderSide.buy
          ? session.buy(r.ticker, r.quantity, now)
          : session.sell(r.ticker, r.quantity, now);
      if (result != OrderResult.filled) return result;
      final fill = session.ledger.last;
      order
        ..filled = r.quantity
        ..filledGross = r.quantity * (fill['price_minor']! as int)
        ..filledFees = fill['fees_minor']! as int;
      session.orders.add(order);
    } else {
      // Réservation atomique avant toute tentative d'exécution.
      if (r.side == OrderSide.buy) {
        final reserve = OrderRules.buyReserve(
          r.quantity,
          r.limitMinor!,
          config,
        );
        session.cash -= reserve;
        order.reservedCash = reserve;
      } else {
        order.reservedShares = r.quantity;
      }
      session.orders.add(order);
      // Un ordre limite déjà au marché s'exécute immédiatement.
      session.match(order, now);
      if (order.status == OrderStatus.filled) result = OrderResult.filled;
    }
    final batch = txn.batch();
    session.persist(batch, now);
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

  @override
  Future<bool> cancelOrder(int id) async {
    final db = await _database();
    return db.transaction((txn) async {
      final rows = await txn.query(
        'stock_orders',
        where: "id = ? AND status IN ('pending', 'partial')",
        whereArgs: [id],
      );
      if (rows.isEmpty) return false;
      final order = LiveOrder.fromRow(rows.single);
      if (order.reservedCash > 0) {
        await txn.rawUpdate(
          "UPDATE bank_accounts SET balance_minor = balance_minor + ? "
          "WHERE id = 'acc_stocks'",
          [order.reservedCash],
        );
      }
      order
        ..reservedCash = 0
        ..reservedShares = 0
        ..status = OrderStatus.cancelled
        ..updatedAtMs = _now();
      await txn.update(
        'stock_orders',
        order.toRow(),
        where: 'id = ?',
        whereArgs: [id],
      );
      return true;
    });
  }

  @override
  Future<List<StockOrder>> getOrders() async {
    final db = await _database();
    final open = await db.query(
      'stock_orders',
      where: "status IN ('pending', 'partial')",
      orderBy: 'id DESC',
    );
    final closed = await db.query(
      'stock_orders',
      where: "status NOT IN ('pending', 'partial')",
      orderBy: 'id DESC',
      limit: 100,
    );
    return [
      for (final row in [...open, ...closed]) _toOrder(LiveOrder.fromRow(row)),
    ];
  }

  static StockOrder _toOrder(LiveOrder o) => StockOrder(
    id: o.id!,
    ticker: o.ticker,
    side: o.side,
    type: o.type,
    tif: o.tif,
    status: o.status,
    quantity: o.quantity,
    filled: o.filled,
    reservedCashMinor: o.reservedCash,
    reservedShares: o.reservedShares,
    filledGrossMinor: o.filledGross,
    createdTick: o.createdTick,
    updatedAtMs: o.updatedAtMs,
    limitMinor: o.limitMinor,
    stopMinor: o.stopMinor,
    failReason: o.failReason,
  );

  @override
  Future<OrderBook> getOrderBook(String ticker) =>
      _session(ticker, (txn, session) async => session.book(ticker));

  @override
  Future<List<MarketNews>> getNews({
    String? ticker,
    String? sectorGroup,
    int limit = 40,
  }) async {
    final db = await _database();
    final rows = await db.query(
      'stock_events_ledger',
      where: ticker == null
          ? null
          : 'ticker = ? OR (ticker IS NULL AND '
                '(sector_group = ? OR sector_group IS NULL))',
      whereArgs: ticker == null ? null : [ticker, sectorGroup ?? ''],
      orderBy: 'tick DESC, id DESC',
      limit: limit,
    );
    return [
      for (final row in rows)
        MarketNews(
          tick: row['tick']! as int,
          title: row['title']! as String,
          summary: row['summary']! as String,
          severityBps: row['severity_bps']! as int,
          ticker: row['ticker'] as String?,
          sectorGroup: row['sector_group'] as String?,
        ),
    ];
  }

  @override
  Future<MarketOverview> getOverview() async {
    final db = await _database();
    final profile = (await db.query('game_profile', where: 'id = 1')).single;
    final tick = profile['current_tick']! as int;
    final ticksPerDay = 24 * 3600 ~/ config.tickSeconds;
    return MarketOverview(
      macro: MacroModel.snapshot(
        profile['world_seed']! as int,
        tick,
        config.macroRegimeTicks,
        ticksPerDay,
      ),
      session: TradingSession.at(tick, ticksPerDay),
    );
  }

  @override
  Future<Fundamentals> getFundamentals(String ticker) => _session(ticker, (
    txn,
    session,
  ) async {
    final asset = session.asset(ticker);
    final price = asset.state.priceMinor;
    final ticksPerDay = session.engine.ticksPerDay;
    // 52 semaines virtuelles de bougies journalières réellement stockées.
    final range = (await txn.rawQuery(
      'SELECT MAX(high_minor) AS high, MIN(low_minor) AS low '
      "FROM stock_candles WHERE ticker = ? AND timeframe = '1d' "
      'AND bucket_start_tick > ?',
      [ticker, session.tick - 364 * ticksPerDay],
    )).single;
    return Fundamentals(
      priceEarningsX10: Fundamentals.priceEarnings(price, asset.state.epsMinor),
      marketCapMinor: BigInt.from(price) * BigInt.from(asset.stock.totalShares),
      dividendYieldBps: asset.state.dividendYieldBps,
      betaPct: asset.stock.betaBps,
      availableShares: asset.available,
      floatShares: asset.floatShares,
      high52Minor: (range['high'] as int?) ?? price,
      low52Minor: (range['low'] as int?) ?? price,
      fundamentalMinor: asset.state.fundamentalMinor,
    );
  });
}
