abstract class MarketCalendar {
  int tickFromElapsed(Duration elapsed);
  DateTime get lastTickTime;
  Future<DateTime> restoreLastTickTime();
  Future<void> saveLastTickTime(DateTime time);
}
