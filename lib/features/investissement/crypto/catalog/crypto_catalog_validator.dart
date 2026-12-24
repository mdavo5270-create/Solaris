import 'crypto_definition.dart';

class CryptoCatalogValidator {
  const CryptoCatalogValidator();

  void validate(CryptoCatalog catalog) {
    final symbols = <String>{};
    for (final a in catalog.assets) {
      if (!symbols.add(a.symbol.toUpperCase())) {
        throw FormatException('Symbole en double : ${a.symbol}');
      }
      if (a.priceMinor <= 0) throw FormatException('Prix ≤ 0 : ${a.symbol}');
      if (a.availableUnits < 0) {
        throw FormatException('Stock négatif : ${a.symbol}');
      }
      if (a.decimals < 0 || a.decimals > 8 || a.lotSize < 1) {
        throw FormatException('Précision invalide : ${a.symbol}');
      }
      final supplyUnits =
          BigInt.from(a.circulatingSupply) * BigInt.from(10).pow(a.decimals);
      if (a.circulatingSupply <= 0 ||
          BigInt.from(a.availableUnits) > supplyUnits) {
        throw FormatException(
          'Le flottant dépasse l’offre en circulation : ${a.symbol}',
        );
      }
      if (a.btcBetaBps < 0 || a.btcBetaBps > 300) {
        throw FormatException('Bêta BTC invalide : ${a.symbol}');
      }
      if (a.stable && (a.priceMinor != 100 || a.btcBetaBps != 0)) {
        throw FormatException(
          'Un stablecoin doit rester ancré à 1,00 Lira : ${a.symbol}',
        );
      }
    }
    final ids = <String>{};
    for (final c in catalog.collectibles) {
      if (!ids.add(c.id)) throw FormatException('Objet en double : ${c.id}');
      if (c.kind == CollectibleKind.skin) {
        if (c.priceMinor == null || c.priceMinor! <= 0) {
          throw FormatException('Prix en Lira invalide : ${c.id}');
        }
      } else {
        if (c.priceCurrency == null ||
            !symbols.contains(c.priceCurrency!.toUpperCase()) ||
            c.priceUnits == null ||
            c.priceUnits! <= 0) {
          throw FormatException('Prix en crypto invalide : ${c.id}');
        }
      }
    }
  }
}
