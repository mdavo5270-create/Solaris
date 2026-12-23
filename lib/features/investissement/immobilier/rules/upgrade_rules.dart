import 'immo_math.dart';

const int saleFeeBps = 1200;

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
  int costMinor(int basePriceMinor) => applyBps(basePriceMinor, costBps);
  int gainMinor(int basePriceMinor) => applyBps(basePriceMinor, gainBps);
}

int propertyValueMinor(int basePriceMinor, Iterable<UpgradeType> done) => done
    .toSet()
    .fold(basePriceMinor, (sum, type) => sum + type.gainMinor(basePriceMinor));

int saleProceedsMinor(int valueMinor) =>
    valueMinor - applyBps(valueMinor, saleFeeBps);
