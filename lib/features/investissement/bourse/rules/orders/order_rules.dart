import '../market/int_math.dart';
import '../pricing/stock_market_config.dart';

enum OrderType {
  market('market', 'Marché'),
  limit('limit', 'Limite'),
  stopLoss('stop_loss', 'Stop-Loss'),
  takeProfit('take_profit', 'Take-Profit');

  const OrderType(this.code, this.label);

  final String code;
  final String label;

  static OrderType fromCode(String code) =>
      values.firstWhere((type) => type.code == code);
}

enum TimeInForce {
  gtc('GTC', 'GTC'),
  day('DAY', 'JOUR');

  const TimeInForce(this.code, this.label);

  final String code;
  final String label;

  static TimeInForce fromCode(String code) =>
      values.firstWhere((tif) => tif.code == code);
}

enum OrderStatus {
  pending('En attente'),
  partial('Partiel'),
  filled('Exécuté'),
  cancelled('Annulé'),
  expired('Expiré'),
  rejected('Rejeté');

  const OrderStatus(this.label);

  final String label;

  bool get isOpen => this == pending || this == partial;
}

/// Règles pures des ordres au comptant.
abstract final class OrderRules {
  /// Commission proportionnelle, plus la part fixe au premier remplissage.
  static int fees(
    int grossMinor,
    StockMarketConfig config, {
    bool includeFixed = true,
  }) {
    if (grossMinor <= 0) return 0;
    return mulDiv(grossMinor, config.brokerageFeeBps, 10000) +
        (includeFixed ? config.brokerageFixedMinor : 0);
  }

  /// Somme bloquée par un achat à cours limité : jamais dépassable.
  static int buyReserve(
    int quantity,
    int limitMinor,
    StockMarketConfig config,
  ) {
    final gross = mulDiv(quantity, limitMinor, 1);
    return gross + fees(gross, config);
  }

  /// Déclenchement d'un ordre de protection (toujours à la vente).
  static bool isTriggered(OrderType type, int priceMinor, int stopMinor) =>
      switch (type) {
        OrderType.stopLoss => priceMinor <= stopMinor,
        OrderType.takeProfit => priceMinor >= stopMinor,
        _ => true,
      };
}
