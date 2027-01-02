import 'package:flutter/foundation.dart';

import '../data/construction_repository.dart';
import '../data/models/construction_models.dart';

class ConstructionController extends ChangeNotifier {
  ConstructionController({
    required this.store,
    required this.catalog,
    Future<void> Function()? onChanged,
    int Function()? now,
  }) : _onChanged = onChanged,
       _now = now ?? _utcNowMs;

  final ConstructionStore store;
  final ConstructionCatalog catalog;
  final Future<void> Function()? _onChanged;
  final int Function() _now;

  ConstructionSnapshot? snapshot;
  Object? error;
  bool busy = false;
  bool _disposed = false;

  Future<void> refresh() async {
    if (_disposed) return;
    snapshot = await store.read(nowMs: _now());
    error = null;
    notifyListeners();
  }

  Future<ConstructionOperationResult> foundCompany(String name) =>
      _operate(() => store.foundCompany(name: name, nowMs: _now()));

  Future<ConstructionOperationResult> renameCompany(String name) =>
      _operate(() => store.renameCompany(name: name, nowMs: _now()));

  Future<ConstructionOperationResult> buyResources(
    Map<ConstructionResource, int> quantities,
  ) =>
      _operate(() => store.buyResources(quantities: quantities, nowMs: _now()));

  Future<ConstructionOperationResult> startJob(String buildingId) =>
      _operate(() => store.startJob(buildingId: buildingId, nowMs: _now()));

  Future<ConstructionOperationResult> sellJob(int jobId) =>
      _operate(() => store.sellJob(jobId: jobId, nowMs: _now()));

  Future<int?> closeCompany() async {
    if (busy || _disposed) return null;
    busy = true;
    notifyListeners();
    try {
      final refund = await store.closeCompany(nowMs: _now());
      if (refund != null) {
        await _onChanged?.call();
        await refresh();
      }
      return refund;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<ConstructionOperationResult> _operate(
    Future<ConstructionOperationResult> Function() action,
  ) async {
    if (busy || _disposed) return ConstructionOperationResult.invalidInput;
    busy = true;
    notifyListeners();
    try {
      final result = await action();
      if (result == ConstructionOperationResult.success) {
        await refresh();
        await _onChanged?.call();
      }
      return result;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  static int _utcNowMs() => DateTime.now().toUtc().millisecondsSinceEpoch;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
