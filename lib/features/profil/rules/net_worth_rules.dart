import '../data/models/profil_models.dart';

class NetWorthRules {
  const NetWorthRules._();

  static BigInt total(Iterable<ProfilValueLine> lines) =>
      lines.fold(BigInt.zero, (sum, line) => sum + line.amountMinor);

  static BigInt liquidities(Iterable<ProfilValueLine> lines) => lines
      .where((line) => line.isCash)
      .fold(BigInt.zero, (sum, line) => sum + line.amountMinor);

  static BigInt assets(Iterable<ProfilValueLine> lines) =>
      total(lines) - liquidities(lines);

  static int shareBasisPoints({required BigInt amount, required BigInt total}) {
    if (total <= BigInt.zero) return 0;
    return (amount * BigInt.from(10000) ~/ total).toInt();
  }
}
