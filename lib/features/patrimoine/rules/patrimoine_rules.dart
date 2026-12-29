import '../data/models/patrimoine_models.dart';
import 'patrimoine_config.dart';

/// Règles pures, en arithmétique entière uniquement.
class PatrimoineRules {
  const PatrimoineRules._();

  static int resaleDiscountBps(PatrimoineKind kind) => switch (kind) {
    PatrimoineKind.vehicle => PatrimoineConfig.vehicleResaleDiscountBps,
    PatrimoineKind.collection => PatrimoineConfig.collectionResaleDiscountBps,
  };

  /// Montant crédité à la revente, arrondi au centime inférieur.
  static int resaleValueCents(int purchaseCents, PatrimoineKind kind) =>
      resaleValueBigInt(purchaseCents, kind).toInt();

  static BigInt resaleValueBigInt(int purchaseCents, PatrimoineKind kind) {
    if (purchaseCents < 0) {
      throw ArgumentError.value(purchaseCents, 'purchaseCents');
    }
    final kept = PatrimoineConfig.bpsScale - resaleDiscountBps(kind);
    return BigInt.from(purchaseCents) *
        BigInt.from(kept) ~/
        BigInt.from(PatrimoineConfig.bpsScale);
  }

  static PurchaseResult checkPurchase({
    required int balanceCents,
    required int priceCents,
    required PatrimoineKind kind,
    required bool alreadyOwned,
  }) {
    if (kind == PatrimoineKind.collection && alreadyOwned) {
      return PurchaseResult.alreadyOwned;
    }
    return balanceCents < priceCents
        ? PurchaseResult.insufficientFunds
        : PurchaseResult.success;
  }

  static int totalResaleCents(Iterable<OwnedItem> owned) => owned
      .fold(
        BigInt.zero,
        (total, item) =>
            total +
            BigInt.from(
              resaleValueCents(item.purchasePriceCents, item.category.kind),
            ),
      )
      .toInt();
}
