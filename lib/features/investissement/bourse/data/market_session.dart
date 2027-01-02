import 'package:sqflite/sqflite.dart';

import '../../../../core/database/database_constants.dart';
import '../../../wallet/rules/wallet_card_rules.dart';
import '../catalog/stock_definition.dart';
import '../contracts/stocks_api.dart';
import '../rules/execution/fill_calculator.dart';
import '../rules/market/int_math.dart';
import '../rules/market/macro_model.dart';
import '../rules/market/market_engine.dart';
import '../rules/market/market_events.dart';
import '../rules/market/market_session.dart';
import '../rules/market/order_book.dart';
import '../rules/orders/order_rules.dart';
import '../rules/pricing/stock_market_config.dart';
import '../../../profil/taxes/rules/tax_rules.dart';

class Holding {
  Holding(this.quantity, this.averageCostMinor, {this.stored = true});

  int quantity;
  int averageCostMinor;
  final bool stored;
}

class MarketAsset {
  MarketAsset(this.stock, this.state, this.available, this.floatShares);

  final StockDefinition stock;
  final AssetState state;
  int available;
  final int floatShares;
  int consumedBuy = 0;
  int consumedSell = 0;
  bool dirty = false;
}

class LiveOrder {
  LiveOrder({
    this.id,
    required this.ticker,
    required this.side,
    required this.type,
    required this.tif,
    required this.quantity,
    required this.createdTick,
    required this.updatedAtMs,
    this.status = OrderStatus.pending,
    this.filled = 0,
    this.limitMinor,
    this.stopMinor,
    this.reservedCash = 0,
    this.reservedShares = 0,
    this.filledGross = 0,
    this.filledFees = 0,
    this.expiresTick,
    this.failReason,
  });

  factory LiveOrder.fromRow(Map<String, Object?> row) => LiveOrder(
    id: row['id']! as int,
    ticker: row['ticker']! as String,
    side: OrderSide.values.byName(row['side']! as String),
    type: OrderType.fromCode(row['order_type']! as String),
    tif: TimeInForce.fromCode(row['tif']! as String),
    status: OrderStatus.values.byName(row['status']! as String),
    quantity: row['qty_total']! as int,
    filled: row['qty_filled']! as int,
    limitMinor: row['limit_price_minor'] as int?,
    stopMinor: row['stop_price_minor'] as int?,
    reservedCash: row['reserved_cash_minor']! as int,
    reservedShares: row['reserved_shares']! as int,
    filledGross: row['filled_gross_minor']! as int,
    filledFees: row['filled_fees_minor']! as int,
    createdTick: row['created_tick']! as int,
    expiresTick: row['expires_tick'] as int?,
    updatedAtMs: row['updated_at_ms']! as int,
    failReason: row['fail_reason'] as String?,
  );

  int? id;
  final String ticker;
  final OrderSide side;
  final OrderType type;
  final TimeInForce tif;
  final int quantity;
  final int createdTick;
  final int? limitMinor;
  final int? stopMinor;
  final int? expiresTick;
  OrderStatus status;
  int filled;
  int reservedCash;
  int reservedShares;
  int filledGross;
  int filledFees;
  int updatedAtMs;
  String? failReason;
  bool dirty = false;

  int get remaining => quantity - filled;

  Map<String, Object?> toRow() => {
    'ticker': ticker,
    'side': side.name,
    'order_type': type.code,
    'tif': tif.code,
    'status': status.name,
    'qty_total': quantity,
    'qty_filled': filled,
    'limit_price_minor': limitMinor,
    'stop_price_minor': stopMinor,
    'reserved_cash_minor': reservedCash,
    'reserved_shares': reservedShares,
    'filled_gross_minor': filledGross,
    'filled_fees_minor': filledFees,
    'created_tick': createdTick,
    'expires_tick': expiresTick,
    'updated_at_ms': updatedAtMs,
    'fail_reason': failReason,
  };
}

/// Photographie en mémoire du marché et du Compte Titres. Toutes les
/// opérations (ordres immédiats comme rattrapage) passent par elle, puis sont
/// écrites en un seul batch dans la transaction appelante.
class MarketSession {
  MarketSession._({
    required this.engine,
    required this.assets,
    required this.holdings,
    required this.orders,
    required this.cash,
    required this.capMinor,
    required this.tick,
    required this.calculator,
    required this.sealedTickers,
  }) : _initialCash = cash,
       _initialHoldings = holdings.keys.toSet();

  static Future<MarketSession> load(
    Transaction txn, {
    required List<StockDefinition> catalog,
    required StockMarketConfig config,
    FillCalculator? calculator,
  }) async {
    final profiles = await txn.query('game_profile', where: 'id = 1');
    if (profiles.isEmpty) {
      throw StateError('Game profile was not initialized');
    }
    final profile = profiles.single;
    final engine = MarketEngine(
      seed: profile['world_seed']! as int,
      catalog: catalog,
      config: config,
    );
    final rows = {
      for (final row in await txn.query('market_state'))
        row['ticker']! as String: row,
    };
    final assets = <String, MarketAsset>{};
    for (final stock in catalog) {
      final row = rows[stock.ticker];
      if (row == null) continue;
      final price = row['price_minor']! as int;
      final state = engine.initialState(stock, price);
      if (row['fundamental_price_minor']! as int > 0) {
        state
          ..fundamentalMinor = row['fundamental_price_minor']! as int
          ..emaFastX100 = row['ema_fast_x100']! as int
          ..emaSlowX100 = row['ema_slow_x100']! as int
          ..shockBps = row['shock_bps']! as int
          ..dividendYieldBps = row['dividend_yield_bps']! as int
          ..epsMinor = row['eps_minor']! as int
          ..volatilityBps = row['session_volatility_bps']! as int;
      }
      assets[stock.ticker] =
          MarketAsset(
              stock,
              state,
              row['available_shares']! as int,
              row['float_shares']! as int,
            )
            ..consumedBuy = row['consumed_buy']! as int
            ..consumedSell = row['consumed_sell']! as int;
    }
    final holdings = {
      for (final row in await txn.query('stock_positions'))
        row['ticker']! as String: Holding(
          row['quantity']! as int,
          row['average_cost_minor']! as int,
        ),
    };
    final accounts = await txn.query(
      'bank_accounts',
      columns: const ['balance_minor'],
      where: 'id = ?',
      whereArgs: [DatabaseConstants.accountStocks],
    );
    if (accounts.isEmpty) {
      throw StateError('Le Compte Titres est introuvable.');
    }
    final orders = [
      for (final row in await txn.query(
        'stock_orders',
        where: "status IN ('pending', 'partial')",
        orderBy: 'id',
      ))
        LiveOrder.fromRow(row),
    ];
    final sealedTickers = (await txn.query(
      'holding_sealed_positions',
      columns: const ['ticker'],
    )).map((row) => row['ticker']! as String).toSet();
    return MarketSession._(
      engine: engine,
      assets: assets,
      holdings: holdings,
      orders: orders,
      cash: accounts.single['balance_minor']! as int,
      capMinor: walletCardEarningsCapMinor(
        profile['active_card_id']! as String,
      ),
      tick: profile['current_tick']! as int,
      calculator: calculator ?? FillCalculator(config: engine.config),
      sealedTickers: sealedTickers,
    );
  }

  final MarketEngine engine;
  final Map<String, MarketAsset> assets;
  final Map<String, Holding> holdings;
  final List<LiveOrder> orders;
  final FillCalculator calculator;
  final Set<String> sealedTickers;

  /// Null : carte sans plafond.
  final int? capMinor;
  int cash;
  int tick;

  final int _initialCash;
  final Set<String> _initialHoldings;
  final _touchedHoldings = <String>{};
  final ledger = <Map<String, Object?>>[];
  final taxableEvents =
      <
        ({
          TaxSource source,
          String reference,
          String description,
          int amountMinor,
          int atMs,
        })
      >[];

  StockMarketConfig get config => engine.config;

  int get reservedCash => orders.fold(0, (sum, o) => sum + o.reservedCash);

  int reservedShares(String ticker) => orders
      .where((o) => o.ticker == ticker)
      .fold(0, (sum, o) => sum + o.reservedShares);

  /// Parts détenues et non engagées dans un ordre.
  int freeShares(String ticker) =>
      (holdings[ticker]?.quantity ?? 0) - reservedShares(ticker);

  MarketAsset asset(String ticker) =>
      assets[ticker] ??
      (throw StateError('Action absente du marché : $ticker'));

  OrderBook book(String ticker) {
    final a = asset(ticker);
    return OrderBook.generate(
      stock: a.stock,
      midMinor: a.state.priceMinor,
      seed: engine.seed,
      tick: tick,
      session: TradingSession.at(tick, engine.ticksPerDay),
      volatilityBps: a.state.volatilityBps == 0 ? 16 : a.state.volatilityBps,
    );
  }

  FillResult quoteBuy(String ticker, int quantity) {
    final a = asset(ticker);
    return calculator.buy(
      stock: a.stock,
      midMinor: a.state.priceMinor,
      quantity: quantity,
      book: book(ticker),
      consumed: a.consumedBuy,
    );
  }

  FillResult quoteSell(String ticker, int quantity) {
    final a = asset(ticker);
    return calculator.sell(
      stock: a.stock,
      midMinor: a.state.priceMinor,
      quantity: quantity,
      book: book(ticker),
      consumed: a.consumedSell,
    );
  }

  /// Quantité maximale achetable au marché avec [budget].
  int maxBuy(String ticker, int budget) {
    final a = asset(ticker);
    var low = 0;
    var high = budget ~/ a.state.priceMinor;
    if (high > a.available) high = a.available;
    while (low < high) {
      final middle = low + (high - low + 1) ~/ 2;
      if (quoteBuy(ticker, middle).totalMinor <= budget) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low;
  }

  /// Impact durable d'un ordre : un quart de la profondeur mangée dans le
  /// carnet, absorbé ensuite. Calculé sur le cumul du tick, il ne dépend pas
  /// du découpage en petits ordres.
  void _impact(MarketAsset a, bool buy, int before, int after) {
    final book = this.book(a.stock.ticker);
    final best = (buy ? book.asks : book.bids).first.priceMinor;
    int level(int consumed) => consumed <= 0
        ? 0
        : mulDiv(
                book.walk(buy: buy, shares: consumed).worstPriceMinor - best,
                10000,
                a.state.priceMinor,
              ) ~/
              4;
    a.state.shockBps = clampInt(
      a.state.shockBps + level(after) - level(before),
      -1500,
      1500,
    );
  }

  /// Achat au marché, ou remplissage d'un ordre limite si [order] est fourni.
  OrderResult buy(String ticker, int quantity, int atMs, {LiveOrder? order}) {
    if (quantity <= 0) return OrderResult.invalidQuantity;
    if (sealedTickers.contains(ticker)) {
      return OrderResult.insufficientAvailableShares;
    }
    final a = asset(ticker);
    final fill = quoteBuy(ticker, quantity);
    final gross = fill.grossMinor;
    final fees = OrderRules.fees(
      gross,
      calculator.config,
      includeFixed: order == null || order.filled == 0,
    );
    final total = gross + fees;
    if (total > (order?.reservedCash ?? cash)) {
      return OrderResult.insufficientFunds;
    }
    if (quantity > a.available) return OrderResult.insufficientAvailableShares;
    if (order == null) {
      cash -= total;
    } else {
      order.reservedCash -= total;
    }
    final holding = holdings[ticker] ??= Holding(0, 0, stored: false);
    final shares = holding.quantity + quantity;
    holding.averageCostMinor =
        ((BigInt.from(holding.averageCostMinor) *
                        BigInt.from(holding.quantity) +
                    BigInt.from(total)) ~/
                BigInt.from(shares))
            .toInt();
    holding.quantity = shares;
    a
      ..available -= quantity
      ..consumedBuy += quantity
      ..dirty = true;
    _impact(a, true, a.consumedBuy - quantity, a.consumedBuy);
    _record(
      ticker,
      OrderSide.buy,
      quantity,
      fill.unitMinor,
      fees,
      atMs,
      creditedMinor: 0,
    );
    _progress(order, quantity, gross, fees, atMs);
    return OrderResult.filled;
  }

  /// Vente au marché, ou exécution d'un ordre de vente.
  OrderResult sell(String ticker, int quantity, int atMs, {LiveOrder? order}) {
    if (quantity <= 0) return OrderResult.invalidQuantity;
    if (sealedTickers.contains(ticker)) return OrderResult.insufficientShares;
    final holding = holdings[ticker];
    final usable = order == null ? freeShares(ticker) : order.reservedShares;
    if (holding == null || quantity > usable || quantity > holding.quantity) {
      return OrderResult.insufficientShares;
    }
    final a = asset(ticker);
    final fill = quoteSell(ticker, quantity);
    final gross = fill.grossMinor;
    var fees = OrderRules.fees(
      gross,
      calculator.config,
      includeFixed: order == null || order.filled == 0,
    );
    if (fees > gross) fees = gross;
    final net = gross - fees;
    final basis = BigInt.from(holding.averageCostMinor) * BigInt.from(quantity);
    final profit = BigInt.from(net) > basis
        ? (BigInt.from(net) - basis).toInt()
        : 0;
    // Le plafond de la carte tient compte des sommes réservées.
    final creditedProfit = allowedEarningsMinor(
      balanceMinor: cash + reservedCash,
      earningsMinor: profit,
      capMinor: capMinor,
    );
    final cappedProfit = profit - creditedProfit;
    final credited = net - profit + creditedProfit;
    cash += credited;
    holding.quantity -= quantity;
    _touchedHoldings.add(ticker);
    order?.reservedShares -= quantity;
    a
      ..available += quantity
      ..consumedSell += quantity
      ..dirty = true;
    _impact(a, false, a.consumedSell - quantity, a.consumedSell);
    _record(
      ticker,
      OrderSide.sell,
      quantity,
      fill.unitMinor,
      fees,
      atMs,
      creditedMinor: credited,
      cappedMinor: cappedProfit,
    );
    if (creditedProfit > 0) {
      taxableEvents.add((
        source: TaxSource.stocks,
        reference: 'stock-sale:$ticker:$atMs:${ledger.length}',
        description: 'Plus-value nette réalisée sur $ticker',
        amountMinor: creditedProfit,
        atMs: atMs,
      ));
    }
    _progress(order, quantity, gross, fees, atMs);
    return OrderResult.filled;
  }

  void _record(
    String ticker,
    OrderSide side,
    int quantity,
    int unit,
    int fees,
    int atMs, {
    int? creditedMinor,
    int cappedMinor = 0,
  }) {
    _touchedHoldings.add(ticker);
    ledger.add({
      'ticker': ticker,
      'quantity': quantity,
      'price_minor': unit,
      'fees_minor': fees,
      'side': side.name,
      'created_at': atMs,
      'credited_minor': creditedMinor,
      'capped_minor': cappedMinor,
    });
  }

  int cappedProfitLossMinor({
    required String ticker,
    required int quantity,
    required int netProceedsMinor,
  }) {
    final holding = holdings[ticker];
    if (holding == null || quantity <= 0) return 0;
    final basis = BigInt.from(holding.averageCostMinor) * BigInt.from(quantity);
    final proceeds = BigInt.from(netProceedsMinor);
    final profit = proceeds > basis ? (proceeds - basis).toInt() : 0;
    final credited = allowedEarningsMinor(
      balanceMinor: cash + reservedCash,
      earningsMinor: profit,
      capMinor: capMinor,
    );
    return profit - credited;
  }

  void acquireForHolding({
    required String ticker,
    required int quantity,
    required int priceMinor,
    required int atMs,
  }) {
    if (quantity <= 0) return;
    if (sealedTickers.contains(ticker)) {
      throw StateError('La position $ticker est déjà scellée.');
    }
    final a = asset(ticker);
    if (quantity > a.available) {
      throw StateError('Flottant insuffisant pour $ticker.');
    }
    final holding = holdings[ticker] ??= Holding(0, 0, stored: false);
    final totalShares = holding.quantity + quantity;
    final totalCost =
        BigInt.from(holding.averageCostMinor) * BigInt.from(holding.quantity) +
        BigInt.from(priceMinor) * BigInt.from(quantity);
    holding
      ..quantity = totalShares
      ..averageCostMinor = (totalCost ~/ BigInt.from(totalShares)).toInt();
    a
      ..available -= quantity
      ..dirty = true;
    _touchedHoldings.add(ticker);
    _record(
      ticker,
      OrderSide.buy,
      quantity,
      priceMinor,
      0,
      atMs,
      creditedMinor: 0,
    );
  }

  void cancelSealedOrders(String ticker, int atMs) {
    sealedTickers.add(ticker);
    for (final order in orders) {
      if (order.ticker != ticker || !order.status.isOpen) continue;
      close(order, OrderStatus.cancelled, atMs);
      order
        ..failReason = 'sealed_by_holding'
        ..dirty = true;
    }
  }

  void _progress(LiveOrder? order, int quantity, int gross, int fees, int at) {
    if (order == null) return;
    order
      ..filled += quantity
      ..filledGross += gross
      ..filledFees += fees
      ..updatedAtMs = at
      ..dirty = true;
    if (order.remaining == 0) {
      close(order, OrderStatus.filled, at);
    } else {
      order.status = OrderStatus.partial;
    }
  }

  /// Clôture un ordre et libère ce qu'il réservait encore.
  void close(LiveOrder order, OrderStatus status, int atMs) {
    cash += order.reservedCash;
    order
      ..reservedCash = 0
      ..reservedShares = 0
      ..status = status
      ..updatedAtMs = atMs
      ..dirty = true;
  }

  /// Exécute autant que le carnet le permet à ce tick.
  void match(LiveOrder order, int atMs) {
    if (!order.status.isOpen) return;
    final expires = order.expiresTick;
    if (expires != null && tick >= expires) {
      close(order, OrderStatus.expired, atMs);
      return;
    }
    if (sealedTickers.contains(order.ticker)) {
      close(order, OrderStatus.cancelled, atMs);
      order
        ..failReason = 'sealed_by_holding'
        ..dirty = true;
      return;
    }
    final a = asset(order.ticker);
    if (order.type == OrderType.limit) {
      final isBuy = order.side == OrderSide.buy;
      var quantity = book(order.ticker).sharesWithin(
        buy: isBuy,
        limitMinor: order.limitMinor!,
        consumed: isBuy ? a.consumedBuy : a.consumedSell,
      );
      if (quantity > order.remaining) quantity = order.remaining;
      if (isBuy && quantity > a.available) quantity = a.available;
      if (quantity <= 0) return;
      isBuy
          ? buy(order.ticker, quantity, atMs, order: order)
          : sell(order.ticker, quantity, atMs, order: order);
    } else if (OrderRules.isTriggered(
      order.type,
      a.state.priceMinor,
      order.stopMinor ?? 0,
    )) {
      sell(order.ticker, order.remaining, atMs, order: order);
    }
  }

  Map<String, Object?> assetRow(MarketAsset a, int atMs) => {
    'price_minor': a.state.priceMinor,
    'tick': tick,
    'seed': engine.seed,
    'updated_at': atMs,
    'available_shares': a.available,
    'fundamental_price_minor': a.state.fundamentalMinor,
    'ema_fast_x100': a.state.emaFastX100,
    'ema_slow_x100': a.state.emaSlowX100,
    'shock_bps': a.state.shockBps,
    'session_volatility_bps': a.state.volatilityBps,
    'dividend_yield_bps': a.state.dividendYieldBps,
    'eps_minor': a.state.epsMinor,
    'consumed_buy': a.consumedBuy,
    'consumed_sell': a.consumedSell,
  };

  /// Ajoute au batch tout ce que la session a modifié.
  void persist(Batch batch, int atMs, {bool allAssets = false}) {
    for (final a in assets.values) {
      if (!allAssets && !a.dirty) continue;
      batch.update(
        'market_state',
        assetRow(a, atMs),
        where: 'ticker = ?',
        whereArgs: [a.stock.ticker],
      );
    }
    for (final ticker in _touchedHoldings) {
      final holding = holdings[ticker]!;
      if (holding.quantity == 0) {
        batch.delete(
          'stock_positions',
          where: 'ticker = ?',
          whereArgs: [ticker],
        );
      } else {
        final values = {
          'quantity': holding.quantity,
          'average_cost_minor': holding.averageCostMinor,
        };
        _initialHoldings.contains(ticker)
            ? batch.update(
                'stock_positions',
                values,
                where: 'ticker = ?',
                whereArgs: [ticker],
              )
            : batch.insert('stock_positions', {'ticker': ticker, ...values});
      }
    }
    for (final order in orders) {
      if (order.id == null) {
        batch.insert('stock_orders', order.toRow());
      } else if (order.dirty) {
        batch.update(
          'stock_orders',
          order.toRow(),
          where: 'id = ?',
          whereArgs: [order.id],
        );
      }
    }
    for (final row in ledger) {
      batch.insert('stock_ledger', row);
    }
    if (cash != _initialCash) {
      batch.rawUpdate(
        'UPDATE bank_accounts SET balance_minor = ? WHERE id = ?',
        [cash, DatabaseConstants.accountStocks],
      );
    }
  }

  static Map<String, Object?> eventRow(MarketEvent event, int atMs) => {
    'tick': event.tick,
    'ticker': event.ticker,
    'sector_group': event.sectorGroup,
    'event_type': event.type.code,
    'severity_bps': event.severityBps,
    'title': event.title,
    'summary': event.summary,
    'created_at_ms': atMs,
  };

  Map<String, Object?> macroRow(int atMs) {
    final macro = MacroModel.snapshot(
      engine.seed,
      tick,
      config.macroRegimeTicks,
      engine.ticksPerDay,
    );
    return {
      'id': 1,
      'regime': macro.regime.name,
      'policy_rate_bps': macro.policyRateBps,
      'inflation_bps': macro.inflationBps,
      'sentiment_bps': macro.sentimentBps,
      'seed': engine.seed,
      'tick': tick,
      'updated_at_ms': atMs,
    };
  }
}
