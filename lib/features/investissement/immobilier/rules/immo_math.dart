/// Calculs en entiers : montants en centimes, taux en points de base.
const int bpsDenominator = 10000;
const int baseRentBps = 50;

/// `amountMinor * bps / 10 000`, arrondi vers zéro, sans dépassement
/// intermédiaire.
int applyBps(int amountMinor, int bps) =>
    applyBpsBigInt(BigInt.from(amountMinor), bps).toInt();

BigInt applyBpsBigInt(BigInt amountMinor, int bps) =>
    amountMinor * BigInt.from(bps) ~/ BigInt.from(bpsDenominator);

int monthlyRentMinor(int valueMinor, {int bonusBps = 0}) =>
    applyBps(applyBps(valueMinor, baseRentBps), bpsDenominator + bonusBps);
