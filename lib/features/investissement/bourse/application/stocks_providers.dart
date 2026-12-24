import 'package:flutter/foundation.dart';

import '../contracts/stocks_api.dart';

class StocksProviders extends ChangeNotifier {
  StocksProviders(this.api);

  final StocksApi api;
  List<StockQuote> quotes = const [];
  List<StockPosition> positions = const [];
  int stocksCashMinor = 0;
  int checkingCashMinor = 0;
  int _marketRevision = 0;
  bool loading = false;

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
