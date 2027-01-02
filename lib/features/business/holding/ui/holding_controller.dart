import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/engine/account_balance_events.dart';
import '../rules/holding_config.dart';
import '../data/holding_models.dart';
import '../data/holding_repository.dart';

class HoldingController extends ChangeNotifier {
  HoldingController({required this.repository, this.onChanged}) {
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _refreshWhenProgressing(),
    );
  }

  final HoldingStore repository;
  final Future<void> Function()? onChanged;
  HoldingSnapshot? snapshot;
  Object? error;
  bool busy = false;
  bool _disposed = false;
  bool _refreshing = false;
  late final Timer _refreshTimer;

  Future<void> refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      snapshot = await repository.read();
      error = null;
    } catch (caught) {
      error = caught;
      rethrow;
    } finally {
      _refreshing = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> _refreshWhenProgressing() async {
    final current = snapshot;
    if (_disposed ||
        _refreshing ||
        busy ||
        current == null ||
        !current.holdingExists ||
        current.status != 'en_cours' ||
        (current.currentStage ?? 5) >= 5) {
      return;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final stage = current.currentStage ?? 0;
    final stageEnds = current.stageEndsAtMs;
    var nextDeadline = stageEnds;
    if (stage == 0) {
      final started = current.stageStartedAtMs;
      if (started != null) {
        final duration = HoldingConfig.stageDurationMs(0);
        final nextAcquisition =
            started +
            (current.sealedTargetCount + 1) * duration / HoldingConfig.topCount;
        final candidate = nextAcquisition.round();
        if (stageEnds == null || candidate < stageEnds) {
          nextDeadline = candidate;
        }
      }
    }
    if (nextDeadline == null || now < nextDeadline) return;
    try {
      await refresh();
    } catch (_) {
      // refresh() stores the error for the screen; the periodic timer must not
      // create an unhandled asynchronous error.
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
      if (result == HoldingActionResult.success) {
        AccountBalanceEvents.publish();
        await onChanged?.call();
      }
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
    _refreshTimer.cancel();
    super.dispose();
  }
}
