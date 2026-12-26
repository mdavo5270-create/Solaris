import 'package:flutter/foundation.dart';

import '../data/business_repository.dart';
import '../data/models/business_models.dart';

class BusinessController extends ChangeNotifier {
  BusinessController({required this.store});

  final BusinessStore store;
  BusinessSnapshot? _snapshot;
  bool _busy = false;
  bool _disposed = false;

  BusinessSnapshot? get snapshot => _snapshot;
  bool get busy => _busy;

  Future<void> refresh() async {
    final snapshot = await store.read();
    if (_disposed) return;
    _snapshot = snapshot;
    notifyListeners();
  }

  /// Renvoie null si une opération est déjà en cours (double appui).
  Future<SlotPurchaseResult?> buySlot() => _guard(store.buySlot);

  Future<bool?> transfer(BusinessTransferKind kind, int amountMinor) =>
      _guard(() => store.transfer(kind, amountMinor));

  Future<T?> _guard<T>(Future<T> Function() action) async {
    if (_busy) return null;
    _busy = true;
    notifyListeners();
    try {
      final result = await action();
      await refresh();
      return result;
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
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
}
