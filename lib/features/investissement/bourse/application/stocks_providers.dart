import 'package:flutter/foundation.dart';

import '../../../../core/engine/account_balance_events.dart';
import '../../../../core/engine/market_update_events.dart';
import '../catalog/stock_definition.dart';
import '../contracts/stocks_api.dart';
import '../contracts/trading_api.dart';

class StocksProviders extends ChangeNotifier {
  StocksProviders(this.api, {bool catchUpPending = false})
    : _isCatchingUp = catchUpPending;

  final StocksApi api;
  List<StockQuote> quotes = const [];
  List<StockPosition> positions = const [];
  int stocksCashMinor = 0;
  int checkingCashMinor = 0;
  int _marketRevision = 0;
  bool loading = false;
  List<StockOrder> orders = const [];

  /// Fonctions avancées, absentes des API simplifiées.
  TradingApi? get trading {
    final Object source = api;
    return source is TradingApi ? source : null;
  }

  /// Somme bloquée par les ordres d'achat en attente.
  int get reservedCashMinor =>
      orders.fold(0, (sum, o) => sum + o.reservedCashMinor);

  /// Cash du Compte Titres, réservations comprises (patrimoine).
  int get stocksWealthCashMinor => stocksCashMinor + reservedCashMinor;

  int reservedShares(String ticker) => orders
      .where((o) => o.ticker == ticker)
      .fold(0, (sum, o) => sum + o.reservedShares);

  bool _isCatchingUp;
  bool _disposed = false;
  Future<void>? _pendingCatchUp;

  /// Vrai tant que les prix affichés datent d'avant le rattrapage hors-ligne.
  bool get isCatchingUp => _isCatchingUp;

  /// Rejoue le temps hors-ligne puis recharge l'état. En cas d'échec, les
  /// ordres restent verrouillés.
  Future<void> catchUp() => _pendingCatchUp ??= _runCatchUp().whenComplete(
    () => _pendingCatchUp = null,
  );

  Future<void> _runCatchUp() async {
    _setCatchingUp(true);
    final advancedTicks = await api.advanceMarket();
    if (advancedTicks > 0) {
      _marketRevision += advancedTicks;
      AccountBalanceEvents.notify();
    }
    await refresh(publishMarketUpdate: false);
    _setCatchingUp(false);
  }

  void _setCatchingUp(bool value) {
    if (_isCatchingUp == value) return;
    _isCatchingUp = value;
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  int get marketRevision => _marketRevision;

  BigInt get portfolioMarketValueMinor {
    final prices = {
      for (final quote in quotes) quote.stock.ticker: quote.priceMinor,
    };
    return positions.fold(BigInt.zero, (total, position) {
      final price = prices[position.stock.ticker];
      if (price == null) return total;
      return total + BigInt.from(position.quantity) * BigInt.from(price);
    });
  }

  Future<void> refresh({bool publishMarketUpdate = true}) async {
    loading = true;
    try {
      final nextQuotes = await api.getQuotes();
      final nextPositions = await api.getPositions();
      final nextStocksCashMinor = await api.getStocksCashMinor();
      final nextCheckingCashMinor = await api.getCheckingCashMinor();
      final nextOrders = await trading?.getOrders();
      if (nextOrders != null) orders = nextOrders;
      quotes = nextQuotes;
      positions = nextPositions;
      stocksCashMinor = nextStocksCashMinor;
      checkingCashMinor = nextCheckingCashMinor;
      if (publishMarketUpdate) MarketUpdateEvents.publish(MarketUpdate.stocks);
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<bool> deposit(int amountMinor) async {
    final success = await api.depositToStocks(amountMinor);
    if (success) {
      await refresh();
      AccountBalanceEvents.notify();
    }
    return success;
  }

  Future<bool> withdraw(int amountMinor) async {
    final success = await api.withdrawFromStocks(amountMinor);
    if (success) {
      await refresh();
      AccountBalanceEvents.notify();
    }
    return success;
  }

  Future<OrderResult> placeOrder(OrderRequest request) async {
    final result = await trading!.placeOrder(request);
    await refresh();
    if (result == OrderResult.placed || result == OrderResult.filled) {
      AccountBalanceEvents.notify();
    }
    return result;
  }

  Future<bool> cancelOrder(int id) async {
    final cancelled = await trading!.cancelOrder(id);
    await refresh();
    if (cancelled) AccountBalanceEvents.notify();
    return cancelled;
  }

  Future<OrderResult> buy(StockDefinition stock, int quantity) async {
    final result = await api.buy(stock, quantity);
    await refresh();
    if (result == OrderResult.filled) AccountBalanceEvents.notify();
    return result;
  }

  Future<OrderResult> buyForAmount(
    StockDefinition stock,
    int amountMinor,
  ) async {
    final result = await api.buyForAmount(stock, amountMinor);
    await refresh();
    if (result == OrderResult.filled) AccountBalanceEvents.notify();
    return result;
  }

  Future<OrderResult> sell(StockDefinition stock, int quantity) async {
    final result = await api.sell(stock, quantity);
    await refresh();
    if (result == OrderResult.filled) AccountBalanceEvents.notify();
    return result;
  }

  Future<OrderResult> sellAll(StockDefinition stock) async {
    final result = await api.sellAll(stock);
    await refresh();
    if (result == OrderResult.filled) AccountBalanceEvents.notify();
    return result;
  }

  Future<void> advanceMarket() async {
    final advancedTicks = await api.advanceMarket();
    if (advancedTicks > 0) {
      _marketRevision += advancedTicks;
      await refresh();
      AccountBalanceEvents.notify();
    }
  }
}
