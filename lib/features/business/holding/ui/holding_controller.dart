import 'package:flutter/foundation.dart';

import '../data/holding_models.dart';
import '../data/holding_repository.dart';

class HoldingController extends ChangeNotifier {
  HoldingController({required this.repository});

  final HoldingStore repository;
  HoldingSnapshot? snapshot;
  Object? error;
  bool busy = false;
  bool _disposed = false;

  Future<void> refresh() async {
    try {
      snapshot = await repository.read();
      error = null;
    } catch (caught) {
      error = caught;
      rethrow;
    } finally {
      if (!_disposed) notifyListeners();
    }
  }

  Future<HoldingActionResult> _run(
    Future<HoldingActionResult> Function() action,
  ) async {
    if (busy) return HoldingActionResult.unavailable;
    busy = true;
    if (!_disposed) notifyListeners();
    try {
      final result = await action();
      await refresh();
      return result;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<HoldingActionResult> create(String name) =>
      _run(() => repository.create(name));

  Future<HoldingActionResult> resume() => _run(repository.resume);

  Future<HoldingActionResult> rename(String name) =>
      _run(() => repository.rename(name));

  Future<HoldingActionResult> close() => _run(repository.close);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
