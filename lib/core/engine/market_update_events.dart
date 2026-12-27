import 'dart:async';

enum MarketUpdate { stocks, crypto }

class MarketUpdateEvents {
  MarketUpdateEvents._();

  static final StreamController<MarketUpdate> _controller =
      StreamController<MarketUpdate>.broadcast();

  static Stream<MarketUpdate> get stream => _controller.stream;

  static void publish(MarketUpdate update) => _controller.add(update);
}
