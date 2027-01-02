import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/engine/market_update_events.dart';
import '../contracts/crypto_api.dart';
import '../rules/execution/crypto_order_validator.dart';

/// État partagé par les écrans.
class CryptoController extends ChangeNotifier {
  CryptoController(this.api);

  final CryptoApi api;
  CryptoSnapshot? snapshot;
  Object? error;
  bool balanceHidden = false;

  Timer? _timer;
  bool _disposed = false;
  bool _refreshing = false;

  Future<void> start({bool active = true}) async {
    await refresh();
    if (_disposed) return;
    setActive(active);
  }

  void setActive(bool active) {
    if (active) {
      if (_timer == null || !_timer!.isActive) {
        _timer = Timer.periodic(const Duration(minutes: 1), (_) => refresh());
      }
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  Future<void> refresh({bool publishMarketUpdate = true}) async {
    if (_refreshing || _disposed) return;
    _refreshing = true;
    var refreshed = false;
    try {
      snapshot = await api.snapshot();
      error = null;
      refreshed = true;
    } catch (e) {
      error = e;
    } finally {
      _refreshing = false;
    }
    if (!_disposed) {
      notifyListeners();
      if (refreshed && publishMarketUpdate) {
        MarketUpdateEvents.publish(MarketUpdate.crypto);
      }
    }
  }

  void toggleBalance() {
    balanceHidden = !balanceHidden;
    notifyListeners();
  }

  /// Exécute une opération puis recharge l'état.
  Future<CryptoResult> run(Future<CryptoResult> Function() action) async {
    final result = await action();
    await _reload();
    return result;
  }

  Future<void> toggleFavorite(String symbol) async {
    final current = snapshot!.quote(symbol).favorite;
    await api.setFavorite(symbol, !current);
    await _reload();
  }

  Future<void> _reload() async {
    if (_disposed) return;
    snapshot = await api.snapshot();
    if (!_disposed) {
      notifyListeners();
      MarketUpdateEvents.publish(MarketUpdate.crypto);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
