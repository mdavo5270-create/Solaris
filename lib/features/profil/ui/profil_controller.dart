import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/engine/account_balance_events.dart';
import '../../../core/engine/market_update_events.dart';
import '../data/models/profil_models.dart';
import '../data/profil_repository.dart';

class ProfilController extends ChangeNotifier {
  ProfilController({required this.store}) {
    _accountSubscription = AccountBalanceEvents.stream.listen((_) {
      unawaited(_refreshFromMarket());
    });
  }

  final ProfilStore store;
  ProfilSnapshot? snapshot;
  bool _disposed = false;
  bool _refreshing = false;
  bool _refreshPending = false;
  StreamSubscription<MarketUpdate>? _marketSubscription;
  StreamSubscription<void>? _accountSubscription;

  void setActive(bool active) {
    if (active && _marketSubscription == null) {
      _marketSubscription = MarketUpdateEvents.stream.listen((_) {
        unawaited(_refreshFromMarket());
      });
    } else if (!active && _marketSubscription != null) {
      unawaited(_marketSubscription?.cancel());
      _marketSubscription = null;
    }
  }

  Future<void> _refreshFromMarket() async {
    try {
      await refresh();
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'Solaris Profil market update',
        ),
      );
    }
  }

  Future<void> refresh() async {
    if (_disposed) return;
    if (_refreshing) {
      _refreshPending = true;
      return;
    }
    _refreshing = true;
    try {
      do {
        _refreshPending = false;
        snapshot = await store.read();
      } while (_refreshPending && !_disposed);
    } finally {
      _refreshing = false;
      _refreshPending = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_marketSubscription?.cancel());
    unawaited(_accountSubscription?.cancel());
    super.dispose();
  }
}
