/// Calculs en entiers : montants en centimes, taux en points de base.
const int bpsDenominator = 10000;
const int baseRentBps = 50;

/// `amountMinor * bps / 10 000`, arrondi vers zéro, sans dépassement
/// intermédiaire.
int applyBps(int amountMinor, int bps) =>
    (BigInt.from(amountMinor) * BigInt.from(bps) ~/ BigInt.from(bpsDenominator))
        .toInt();

int monthlyRentMinor(int valueMinor, {int bonusBps = 0}) =>
    applyBps(applyBps(valueMinor, baseRentBps), bpsDenominator + bonusBps);
