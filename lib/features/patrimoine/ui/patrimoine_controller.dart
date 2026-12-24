import 'package:flutter/foundation.dart';

import '../data/models/patrimoine_models.dart';
import '../data/patrimoine_repository.dart';

class PatrimoineController extends ChangeNotifier {
  PatrimoineController({required this.catalog, required this.store})
    : _byId = {for (final item in catalog) item.id: item};

  final List<CatalogItem> catalog;
  final PatrimoineStore store;
  final Map<String, CatalogItem> _byId;

  PatrimoineSnapshot _snapshot = const PatrimoineSnapshot(
    balanceCents: 0,
    owned: [],
  );
  bool _busy = false;
  bool _disposed = false;

  int get balanceCents => _snapshot.balanceCents;
  List<OwnedItem> get owned => _snapshot.owned;
  bool get busy => _busy;

  CatalogItem? item(String id) => _byId[id];

  List<CatalogItem> itemsOf(PatrimoineCategory category) =>
      catalog.where((item) => item.category == category).toList();

  List<OwnedItem> ownedOf(PatrimoineCategory category) =>
      owned.where((item) => item.category == category).toList();

  bool owns(String itemId) => owned.any((item) => item.itemId == itemId);

  Future<void> refresh() async {
    final snapshot = await store.read();
    if (_disposed) return;
    _snapshot = snapshot;
    notifyListeners();
  }

  /// Renvoie null si une opération est déjà en cours (double appui).
  Future<PurchaseResult?> buy(CatalogItem item) =>
      _guard(() => store.buy(item));

  Future<SaleResult?> sell(OwnedItem item) => _guard(() => store.sell(item.id));

  Future<T?> _guard<T>(Future<T> Function() action) async {
    if (_busy) return null;
    _busy = true;
    try {
      final result = await action();
      await refresh();
      return result;
    } finally {
      _busy = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
