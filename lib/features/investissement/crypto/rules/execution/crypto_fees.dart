/// Frais de réseau : un pourcentage qui suit la congestion de l'heure,
/// avec un minimum d'un centime. Arithmétique entière uniquement.
class CryptoFees {
  const CryptoFees();

  /// Entre 40 et 99 points de base selon l'heure.
  int rateBps(String symbol, int hour) {
    var h = hour;
    for (final c in symbol.codeUnits) {
      h = (h * 31 + c) % 1000003;
    }
    return 40 + h % 60;
  }

  int fee(int subtotalMinor, int bps) {
    if (subtotalMinor <= 0) return 0;
    return feeBigInt(BigInt.from(subtotalMinor), bps).toInt();
  }

  BigInt feeBigInt(BigInt subtotalMinor, int bps) {
    if (subtotalMinor <= BigInt.zero) return BigInt.zero;
    final fee =
        (subtotalMinor * BigInt.from(bps) + BigInt.from(9999)) ~/
        BigInt.from(10000);
    return fee < BigInt.one ? BigInt.one : fee;
  }
}
