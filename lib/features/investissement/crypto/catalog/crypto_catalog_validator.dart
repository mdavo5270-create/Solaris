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
    }
    final ids = <String>{};
    for (final c in catalog.collectibles) {
      if (!ids.add(c.id)) throw FormatException('Objet en double : ${c.id}');
      if (c.priceMinor <= 0) throw FormatException('Prix ≤ 0 : ${c.id}');
    }
  }
}
