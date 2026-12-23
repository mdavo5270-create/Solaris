import 'package:flutter/foundation.dart';

import '../contracts/stocks_api.dart';

class StocksProviders extends ChangeNotifier {
  StocksProviders(this.api);

  final StocksApi api;
  List<StockQuote> quotes = const [];
  List<StockPosition> positions = const [];
  int stocksCashMinor = 0;
  int checkingCashMinor = 0;
  bool loading = false;

  Future<void> refresh() async {
    loading = true;
    notifyListeners();
    quotes = await api.getQuotes();
    positions = await api.getPositions();
    stocksCashMinor = await api.getStocksCashMinor();
    checkingCashMinor = await api.getCheckingCashMinor();
    loading = false;
    notifyListeners();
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
    await api.advanceMarket();
    await refresh();
  }
}
