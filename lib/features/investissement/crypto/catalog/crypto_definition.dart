enum CryptoType { coin, token }

class CryptoAsset {
  const CryptoAsset({
    required this.symbol,
    required this.name,
    required this.type,
    required this.priceMinor,
    required this.decimals,
    required this.lotSize,
    required this.availableUnits,
    required this.circulatingSupply,
    required this.volatilityBps,
    this.btcBetaBps = 100,
    required this.stable,
  });

  final String symbol;
  final String name;
  final CryptoType type;

  /// Prix de référence en centimes pour [lotSize] jetons.
  final int priceMinor;

  /// Nombre de décimales des quantités : 1 jeton = 10^decimals unités.
  final int decimals;

  /// 1 sauf pour les jetons valant moins d'un centime (SHIB, PEPE).
  final int lotSize;
  final int availableUnits;
  final int circulatingSupply;

  /// Volatilité horaire maximale, en points de base.
  final int volatilityBps;
  final int btcBetaBps;
  final bool stable;

  /// Unités correspondant à un prix unitaire.
  BigInt get unitsPerPrice =>
      BigInt.from(10).pow(decimals) * BigInt.from(lotSize);

  factory CryptoAsset.fromJson(Map<String, dynamic> json) => CryptoAsset(
    symbol: json['symbol'] as String,
    name: json['name'] as String,
    type: CryptoType.values.byName(json['type'] as String),
    priceMinor: json['priceMinor'] as int,
    decimals: json['decimals'] as int,
    lotSize: json['lotSize'] as int,
    availableUnits: json['availableUnits'] as int,
    circulatingSupply: json['circulatingSupply'] as int,
    volatilityBps: json['volatilityBps'] as int,
    btcBetaBps:
        json['btcBetaBps'] as int? ?? (json['stable'] as bool ? 0 : 100),
    stable: json['stable'] as bool,
  );
}

enum CollectibleKind { skin, nft }

class CryptoCollectible {
  const CryptoCollectible({
    required this.id,
    required this.kind,
    required this.name,
    required this.collection,
    this.priceMinor,
    this.priceCurrency,
    this.priceUnits,
    this.image,
  });

  final String id;
  final CollectibleKind kind;
  final String name;
  final String collection;
  final int? priceMinor;
  final String? priceCurrency;
  final int? priceUnits;

  /// Chemin d'asset du visuel final, quand il existera.
  final String? image;
}

class CryptoCatalog {
  const CryptoCatalog({required this.assets, required this.collectibles});

  final List<CryptoAsset> assets;
  final List<CryptoCollectible> collectibles;

  CryptoAsset asset(String symbol) =>
      assets.firstWhere((a) => a.symbol == symbol);

  CryptoCollectible collectible(String id) =>
      collectibles.firstWhere((c) => c.id == id);
}
