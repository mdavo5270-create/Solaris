import 'package:flutter/foundation.dart';

import '../../../../core/engine/market_update_events.dart';
import '../contracts/stocks_api.dart';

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
    await advanceMarket();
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

  Future<void> refresh() async {
    loading = true;
    try {
      final nextQuotes = await api.getQuotes();
      final nextPositions = await api.getPositions();
      final nextStocksCashMinor = await api.getStocksCashMinor();
      final nextCheckingCashMinor = await api.getCheckingCashMinor();
      quotes = nextQuotes;
      positions = nextPositions;
      stocksCashMinor = nextStocksCashMinor;
      checkingCashMinor = nextCheckingCashMinor;
      MarketUpdateEvents.publish(MarketUpdate.stocks);
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<bool> deposit(int amountMinor) async {
    final success = await api.depositToStocks(amountMinor);
    if (success) await refresh();
    return success;
  }

  Future<bool> withdraw(int amountMinor) async {
    final success = await api.withdrawFromStocks(amountMinor);
    if (success) await refresh();
    return success;
  }

  Future<void> advanceMarket() async {
    final advancedTicks = await api.advanceMarket();
    if (advancedTicks > 0) {
      _marketRevision += advancedTicks;
      await refresh();
    }
  }
}
