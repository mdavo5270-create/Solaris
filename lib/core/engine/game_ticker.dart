import 'dart:async';

class GameTicker {
  GameTicker({
    required this.interval,
    required Future<void> Function() onTick,
    required void Function(Object error, StackTrace stackTrace) onError,
  }) : _onTick = onTick,
       _onError = onError;

  final Duration interval;
  final Future<void> Function() _onTick;
  final void Function(Object error, StackTrace stackTrace) _onError;
  Timer? _timer;
  bool _running = false;

  bool get isRunning => _timer?.isActive ?? false;

  void start() {
    if (isRunning) return;
    _timer = Timer.periodic(interval, (_) => unawaited(_runTick()));
  }

  Future<void> _runTick() async {
    if (_running) return;
    _running = true;
    try {
      await _onTick();
    } catch (error, stackTrace) {
      _onError(error, stackTrace);
    } finally {
      _running = false;
    }
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }
}
