/// Séances virtuelles : le marché ne ferme jamais, seule son intensité change.
enum TradingSession {
  asian('Séance asiatique', volatilityPct: 100, volumePct: 90, spreadPct: 105),
  european(
    'Séance européenne',
    volatilityPct: 120,
    volumePct: 130,
    spreadPct: 85,
  ),
  american(
    'Séance américaine',
    volatilityPct: 135,
    volumePct: 150,
    spreadPct: 80,
  ),
  night('Nuit calme', volatilityPct: 55, volumePct: 45, spreadPct: 145);

  const TradingSession(
    this.label, {
    required this.volatilityPct,
    required this.volumePct,
    required this.spreadPct,
  });

  final String label;
  final int volatilityPct;
  final int volumePct;
  final int spreadPct;

  static TradingSession at(int tick, int ticksPerDay) {
    final hour = (tick % ticksPerDay) * 24 ~/ ticksPerDay;
    if (hour < 7) return asian;
    if (hour < 13) return european;
    if (hour < 21) return american;
    return night;
  }
}
