import '../data/models/construction_models.dart';

abstract final class ConstructionRules {
  static void validateCatalog(ConstructionCatalog catalog) {
    if (catalog.buildings.length != 9 ||
        catalog.closureRefundBps > 10000 ||
        catalog.creationCostLira <= 0 ||
        catalog.renameCostLira <= 0) {
      throw StateError('Configuration du catalogue Construction invalide.');
    }
    for (var index = 0; index < catalog.buildings.length; index++) {
      final building = catalog.buildings[index];
      if (building.durationHours <= 0 ||
          building.siteFeesLira <= 0 ||
          building.totalCostLira <= 0 ||
          building.salePriceLira <= 0 ||
          building.unlockDelivered < 0 ||
          building.unlockCapitalizationLira < 0) {
        throw StateError('Données invalides pour ${building.id}.');
      }
      final resourceCost = ConstructionResource.values.fold<int>(
        0,
        (sum, resource) =>
            sum +
            building.quantityFor(resource) * catalog.unitPricesLira[resource]!,
      );
      if (resourceCost + building.siteFeesLira != building.totalCostLira ||
          building.salePriceLira - building.totalCostLira !=
              building.profitLira) {
        throw StateError('Coûts incohérents pour ${building.id}.');
      }
      if (index > 0) {
        final previous = catalog.buildings[index - 1];
        if (previous.profitLira * building.durationHours >=
            building.profitLira * previous.durationHours) {
          throw StateError('Le profit horaire doit croître par palier.');
        }
        if (building.unlockDelivered < previous.unlockDelivered ||
            building.unlockCapitalizationLira <
                previous.unlockCapitalizationLira) {
          throw StateError('Les conditions de déblocage doivent être triées.');
        }
      }
    }
  }

  static bool isUnlocked({
    required ConstructionBuilding building,
    required int deliveredJobs,
    required int capitalizationMinor,
  }) =>
      deliveredJobs >= building.unlockDelivered &&
      capitalizationMinor >= building.unlockCapitalizationMinor;

  static int resourceCostMinor({
    required ConstructionResource resource,
    required int quantity,
    required ConstructionCatalog catalog,
  }) {
    if (quantity < 0) throw ArgumentError.value(quantity, 'quantity');
    return catalog.unitPriceMinor(resource) * quantity;
  }

  static int maxAffordableUnits({
    required int balanceMinor,
    required ConstructionResource resource,
    required ConstructionCatalog catalog,
  }) {
    if (balanceMinor < 0) throw ArgumentError.value(balanceMinor);
    return balanceMinor ~/ catalog.unitPriceMinor(resource);
  }

  static int endAtMs({
    required ConstructionBuilding building,
    required int startedAtMs,
  }) {
    final end = BigInt.from(startedAtMs) + BigInt.from(building.durationMs);
    if (!end.isValidInt) throw StateError('Échéance de chantier invalide.');
    return end.toInt();
  }

  static int remainingMs({
    required int startedAtMs,
    required int endsAtMs,
    required int nowMs,
  }) {
    if (nowMs < startedAtMs) {
      throw StateError('L’horloge est antérieure au début du chantier.');
    }
    return (endsAtMs - nowMs).clamp(0, endsAtMs - startedAtMs);
  }

  static int closureRefundMinor({
    required int capitalizationMinor,
    required int refundBps,
  }) {
    if (capitalizationMinor < 0 || refundBps < 0 || refundBps > 10000) {
      throw ArgumentError('Capitalisation ou taux de remboursement invalide.');
    }
    return (BigInt.from(capitalizationMinor) *
            BigInt.from(refundBps) ~/
            BigInt.from(10000))
        .toInt();
  }
}
