import '../../catalog/crypto_definition.dart';

/// Conversions quantité ↔ montant. BigInt évite tout dépassement
/// (y compris sur le web, limité à 2^53).
class CryptoPositionCalculator {
  const CryptoPositionCalculator();

  /// Valeur d'une quantité, arrondie au centime inférieur.
  int value(CryptoAsset asset, int units, int priceMinor) =>
      valueBigInt(asset, units, priceMinor).toInt();

  BigInt valueBigInt(CryptoAsset asset, int units, int priceMinor) =>
      BigInt.from(units) * BigInt.from(priceMinor) ~/ asset.unitsPerPrice;

  /// Coût d'achat, arrondi au centime supérieur.
  int cost(CryptoAsset asset, int units, int priceMinor) {
    final raw = BigInt.from(units) * BigInt.from(priceMinor);
    return ((raw + asset.unitsPerPrice - BigInt.one) ~/ asset.unitsPerPrice)
        .toInt();
  }

  /// Quantité maximale achetable avec [amountMinor].
  int unitsFor(CryptoAsset asset, int amountMinor, int priceMinor) {
    final units =
        BigInt.from(amountMinor) *
        asset.unitsPerPrice ~/
        BigInt.from(priceMinor);
    const max = 9007199254740991;
    return units > BigInt.from(max) ? max : units.toInt();
  }

  int marketCap(CryptoAsset asset, int priceMinor) =>
      (BigInt.from(asset.circulatingSupply) *
              BigInt.from(priceMinor) ~/
              BigInt.from(asset.lotSize))
          .toInt();

  /// Coût restant après la vente de [sold] unités sur [held].
  int remainingCost(int costMinor, int held, int sold) => held <= 0
      ? 0
      : costMinor -
            (BigInt.from(costMinor) * BigInt.from(sold) ~/ BigInt.from(held))
                .toInt();
}
