import 'business_config.dart';

/// Règles pures, en centimes et sans virgule flottante.
abstract final class BusinessRules {
  static bool canBuySlot({
    required int slotsOwned,
    required int remainingCreatableCategories,
  }) =>
      slotsOwned < BusinessConfig.maxSlots && remainingCreatableCategories > 3;

  /// Prix du prochain emplacement quand [slotsOwned] sont possédés :
  /// 1 000 × 1,3^n, arrondi au centime inférieur.
  static BigInt nextSlotPriceMinor(int slotsOwned) {
    if (slotsOwned < BusinessConfig.startingSlots) {
      throw ArgumentError.value(slotsOwned, 'slotsOwned');
    }
    final bought = slotsOwned - BusinessConfig.startingSlots;
    return BigInt.from(BusinessConfig.firstSlotPriceMinor) *
        BigInt.from(100 + BusinessConfig.slotGrowthPercent).pow(bought) ~/
        BigInt.from(100).pow(bought);
  }

  static bool canMerge(BusinessMerge merge, Set<BusinessCategory> owned) =>
      merge.requires.every(owned.contains);
}
