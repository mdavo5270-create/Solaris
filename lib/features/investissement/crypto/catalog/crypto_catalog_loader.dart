import 'dart:convert';

import 'package:flutter/services.dart';

import 'crypto_catalog_validator.dart';
import 'crypto_definition.dart';

class CryptoCatalogLoader {
  const CryptoCatalogLoader();

  static const assetPath = 'assets/catalogs/cryptos.json';

  Future<CryptoCatalog> load() async =>
      parse(await rootBundle.loadString(assetPath));

  CryptoCatalog parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    List<Map<String, dynamic>> list(String key) =>
        (json[key] as List).cast<Map<String, dynamic>>();

    for (final nft in list('nfts')) {
      if (nft['supply'] != 1) {
        throw FormatException('Un NFT doit être unique : ${nft['id']}');
      }
    }

    CryptoCollectible item(Map<String, dynamic> j, CollectibleKind kind) =>
        CryptoCollectible(
          id: j['id'] as String,
          kind: kind,
          name: j['name'] as String,
          collection: j['collection'] as String? ?? 'Skin du jeu',
          priceMinor: j['priceMinor'] as int?,
          priceCurrency: j['priceCurrency'] as String?,
          priceUnits: j['priceUnits'] as int?,
          image: j['image'] as String?,
        );

    final catalog = CryptoCatalog(
      assets: list('assets').map(CryptoAsset.fromJson).toList(),
      collectibles: [
        for (final j in list('skins')) item(j, CollectibleKind.skin),
        for (final j in list('nfts')) item(j, CollectibleKind.nft),
      ],
    );
    const CryptoCatalogValidator().validate(catalog);
    return catalog;
  }
}
