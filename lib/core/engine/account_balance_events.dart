import 'dart:async';

class AccountBalanceEvents {
  AccountBalanceEvents._();

  static final StreamController<void> _controller =
      StreamController<void>.broadcast();

  static Stream<void> get stream => _controller.stream;

  static void publish() => _controller.add(null);
}
