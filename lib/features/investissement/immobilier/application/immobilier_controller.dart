import 'package:flutter/foundation.dart';

import '../catalog/property_definition.dart';
import '../contracts/immo_models.dart';
import '../contracts/immo_repository.dart';

class ImmobilierController extends ChangeNotifier {
  ImmobilierController(this.repository);

  final ImmoRepository repository;
  ImmoSnapshot? _snapshot;
  Object? error;
  bool _disposed = false;

  ImmoSnapshot? get snapshot => _snapshot;

  Future<void> initialize(List<PropertyDefinition> catalog) async {
    await repository.initialize(catalog);
    await refresh();
  }

  Future<void> refresh() async {
    final next = await repository.load();
    if (_disposed) return;
    _snapshot = next;
    error = null;
    notifyListeners();
  }

  Future<ImmoResult> deposit(int amountMinor) =>
      _then(repository.deposit(amountMinor));
  Future<ImmoResult> withdraw(int amountMinor) =>
      _then(repository.withdraw(amountMinor));
  Future<ImmoResult> buy(String id) => _then(repository.buy(id));
  Future<ImmoResult> sell(String id) => _then(repository.sell(id));
  Future<ImmoResult> upgrade(String id, String upgradeId) =>
      _then(repository.upgrade(id, upgradeId));
  Future<ImmoResult> selectCard(String cardId) =>
      _then(repository.selectCard(cardId));
  Future<ImmoResult> toggleEquippedBadge({
    required String cardId,
    required String badgeId,
    int? slotIndex,
  }) => _then(
    repository.toggleEquippedBadge(
      cardId: cardId,
      badgeId: badgeId,
      slotIndex: slotIndex,
    ),
  );

  Future<void> toggleFavorite(String id) async {
    await repository.toggleFavorite(id);
    await refresh();
  }

  Future<ImmoResult> _then(Future<ImmoResult> operation) async {
    final result = await operation;
    await refresh();
    return result;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
