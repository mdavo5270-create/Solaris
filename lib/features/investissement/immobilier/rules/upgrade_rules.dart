import 'immo_math.dart';

const int saleFeeBps = 1200;
const int minSaleFeeBps = 400;

enum UpgradeType {
  paint('paint', 'Peinture neuve', 200, 300),
  kitchen('kitchen', 'Cuisine équipée', 500, 800),
  bathroom('bathroom', 'Salle de bain moderne', 400, 600),
  garden('garden', 'Jardin paysager', 300, 500),
  pool('pool', 'Piscine', 1000, 1400),
  solar('solar', 'Panneaux solaires', 600, 800),
  smartHome('smart_home', 'Maison connectée', 400, 600);

  const UpgradeType(this.id, this.label, this.costBps, this.gainBps);

  final String id;
  final String label;
  final int costBps;
  final int gainBps;

  static UpgradeType? byId(String id) {
    for (final type in values) {
      if (type.id == id) return type;
    }
    return null;
  }

  /// Coût et gain sont calculés sur le prix de base du bien.
  int costMinor(int basePriceMinor, {int discountBps = 0}) {
    final cost = applyBps(basePriceMinor, costBps);
    final discount = discountBps < 0
        ? 0
        : discountBps > bpsDenominator
        ? bpsDenominator
        : discountBps;
    return cost - applyBps(cost, discount);
  }

  int gainMinor(int basePriceMinor) => gainMinorBigInt(basePriceMinor).toInt();

  BigInt gainMinorBigInt(int basePriceMinor) =>
      applyBpsBigInt(BigInt.from(basePriceMinor), gainBps);
}

int propertyValueMinor(int basePriceMinor, Iterable<UpgradeType> done) =>
    propertyValueBigInt(basePriceMinor, done).toInt();

BigInt propertyValueBigInt(int basePriceMinor, Iterable<UpgradeType> done) =>
    done.toSet().fold(
      BigInt.from(basePriceMinor),
      (sum, type) => sum + type.gainMinorBigInt(basePriceMinor),
    );

int effectiveSaleFeeBps({int feeDiscountBps = 0}) {
  final discountedFee = BigInt.from(saleFeeBps) - BigInt.from(feeDiscountBps);
  if (discountedFee < BigInt.from(minSaleFeeBps)) return minSaleFeeBps;
  if (discountedFee > BigInt.from(saleFeeBps)) return saleFeeBps;
  return discountedFee.toInt();
}

int saleProceedsMinor(int valueMinor, {int feeDiscountBps = 0}) =>
    valueMinor -
    applyBps(valueMinor, effectiveSaleFeeBps(feeDiscountBps: feeDiscountBps));
