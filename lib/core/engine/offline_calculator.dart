class OfflineCalculator {
  const OfflineCalculator({this.tickSeconds = 50, this.maximumTicks = 360});

  final int tickSeconds;
  final int maximumTicks;

  int calculateTicks(DateTime now, DateTime lastTickAt) {
    if (now.isBefore(lastTickAt)) return 0;
    final elapsedSeconds = now.difference(lastTickAt).inSeconds;
    if (elapsedSeconds < tickSeconds) return 0;
    final ticks = elapsedSeconds ~/ tickSeconds;
    return ticks > maximumTicks ? maximumTicks : ticks;
  }

  DateTime nextTickAt({
    required DateTime now,
    required DateTime lastTickAt,
    required int ticks,
  }) {
    if (now.isBefore(lastTickAt) || ticks <= 0) return lastTickAt;
    final maxCatchUpSeconds = tickSeconds * maximumTicks;
    if (now.difference(lastTickAt).inSeconds > maxCatchUpSeconds) return now;
    return lastTickAt.add(Duration(seconds: tickSeconds * ticks));
  }
}
