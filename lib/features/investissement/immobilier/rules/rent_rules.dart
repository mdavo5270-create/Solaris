/// Un mois de jeu = 60 ticks de 50 s. La Bourse verse ses dividendes
/// trimestriels tous les 180 ticks.
const int rentPeriodMs = 60 * 50 * 1000;

/// Rattrapage hors-ligne : 6 mois au plus (360 ticks, comme la Bourse).
const int maxCatchUpPeriods = 6;

class RentAccrual {
  const RentAccrual(this.periods, this.anchorMs);

  final int periods;
  final int anchorMs;
}

RentAccrual accrueRent({required int nowMs, required int anchorMs}) {
  if (nowMs <= anchorMs) return RentAccrual(0, anchorMs);
  final periods = (nowMs - anchorMs) ~/ rentPeriodMs;
  if (periods > maxCatchUpPeriods) {
    return RentAccrual(maxCatchUpPeriods, nowMs);
  }
  return RentAccrual(periods, anchorMs + periods * rentPeriodMs);
}
