abstract final class HoldingConfig {
  static const topCount = 40;
  static const minOwnershipPct = 5;
  static const budgetMarginBps = 1000;
  static const businessCashRequiredMinor = 5_000_000_000 * 100;
  static const renameFeeMinor = 10_000_000 * 100;
  static const closureRefundBps = 3000;
  static const maxHoldings = 1;
  static const dividendPaymentTicks = 180;
  static const marketTickSeconds = 50;

  /// Durées des paliers 0 à 4 en minutes. Le palier 5 est permanent.
  static const stageDurationsMinutes = <int>[720, 600, 120, 240, 20];

  static int stageDurationMs(int stage) =>
      stageDurationsMinutes[stage] * 60 * 1000;
}
