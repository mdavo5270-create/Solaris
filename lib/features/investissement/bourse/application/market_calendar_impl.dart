import '../contracts/market_calendar.dart';
import 'market_calendar_storage.dart';

class MarketCalendarImpl implements MarketCalendar {
  @override
  DateTime get lastTickTime => _lastTickTime;

  DateTime _lastTickTime = DateTime.now();

  @override
  int tickFromElapsed(Duration elapsed) =>
      elapsed.inSeconds < 0 ? 0 : elapsed.inSeconds ~/ 50;

  @override
  Future<DateTime> restoreLastTickTime() async {
    final value = await readLastTickTimestamp();
    if (value == null) {
      _lastTickTime = DateTime.now();
      await saveLastTickTime(_lastTickTime);
      return _lastTickTime;
    }
    final timestamp = int.tryParse(value);
    _lastTickTime = timestamp == null
        ? DateTime.now()
        : DateTime.fromMillisecondsSinceEpoch(timestamp);
    return _lastTickTime;
  }

  @override
  Future<void> saveLastTickTime(DateTime time) async {
    _lastTickTime = time;
    await writeLastTickTimestamp(time.millisecondsSinceEpoch.toString());
  }
}
