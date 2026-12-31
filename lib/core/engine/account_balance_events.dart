import 'dart:async';

class AccountBalanceEvents {
  AccountBalanceEvents._();

  static final StreamController<void> _controller =
      StreamController<void>.broadcast();

  static Stream<void> get stream => _controller.stream;

  static void notify() => _controller.add(null);

  static void publish() => notify();
}
