enum PatrimoineKind { vehicle, collection }

enum PatrimoineCategory {
  voiture('voiture', 'voitures', 'Voitures', 'Garage', PatrimoineKind.vehicle),
  aeronef(
    'aeronef',
    'aeronefs',
    'Aéronefs',
    'Aéronefs',
    PatrimoineKind.vehicle,
  ),
  yacht('yacht', 'yachts', 'Yachts', 'Yachts', PatrimoineKind.vehicle),
  moto('moto', 'motos', 'Motos', 'Motos', PatrimoineKind.vehicle),
  piece('piece', 'pieces', 'Pièces', 'Pièces', PatrimoineKind.collection),
  peinture(
    'peinture',
    'peintures',
    'Peintures',
    'Peintures',
    PatrimoineKind.collection,
  ),
  voitureRetro(
    'voiture_retro',
    'voitures_retro',
    'Voitures rétro',
    'Voitures rétro',
    PatrimoineKind.collection,
  ),
  objetUnique(
    'objet_unique',
    'objets_uniques',
    'Objets uniques',
    'Objets uniques',
    PatrimoineKind.collection,
  ),
  bijou('bijou', 'bijoux', 'Bijoux', 'Bijoux', PatrimoineKind.collection),
  timbre('timbre', 'timbres', 'Timbres', 'Timbres', PatrimoineKind.collection);

  const PatrimoineCategory(
    this.key,
    this.file,
    this.title,
    this.ownedTitle,
    this.kind,
  );

  final String key;
  final String file;
  final String title;
  final String ownedTitle;
  final PatrimoineKind kind;

  static PatrimoineCategory fromKey(String key) =>
      values.firstWhere((category) => category.key == key);

  static List<PatrimoineCategory> ofKind(PatrimoineKind kind) =>
      values.where((category) => category.kind == kind).toList(growable: false);
}

class CatalogItem {
  const CatalogItem({
    required this.id,
    required this.name,
    required this.brand,
    required this.category,
    required this.tier,
    required this.rarity,
    required this.priceCents,
    required this.rating,
    this.description = '',
    this.specs = const {},
    this.imageAsset,
  });

  factory CatalogItem.fromJson(Map<String, Object?> json) => CatalogItem(
    id: json['id']! as String,
    name: json['name']! as String,
    brand: json['brand']! as String,
    category: PatrimoineCategory.fromKey(json['category']! as String),
    tier: json['tier']! as String,
    rarity: json['rarity']! as String,
    priceCents: json['priceCents']! as int,
    rating: (json['rating']! as num).toDouble(),
    description: json['description'] as String? ?? '',
    specs: Map<String, Object?>.unmodifiable(
      json['specs'] as Map<String, Object?>? ?? const {},
    ),
    imageAsset: json['imageAsset'] as String?,
  );

  final String id;
  final String name;
  final String brand;
  final PatrimoineCategory category;
  final String tier;
  final String rarity;
  final int priceCents;
  final double rating;
  final String description;
  final Map<String, Object?> specs;
  final String? imageAsset;
}

class OwnedItem {
  const OwnedItem({
    required this.id,
    required this.itemId,
    required this.category,
    required this.purchasePriceCents,
    required this.purchasedAt,
  });

  factory OwnedItem.fromRow(Map<String, Object?> row) => OwnedItem(
    id: row['id']! as String,
    itemId: row['item_id']! as String,
    category: PatrimoineCategory.fromKey(row['category']! as String),
    purchasePriceCents: row['purchase_price_cents']! as int,
    purchasedAt: DateTime.fromMillisecondsSinceEpoch(
      row['purchased_at']! as int,
    ),
  );

  final String id;
  final String itemId;
  final PatrimoineCategory category;
  final int purchasePriceCents;
  final DateTime purchasedAt;
}

class PatrimoineSnapshot {
  const PatrimoineSnapshot({required this.balanceCents, required this.owned});

  final int balanceCents;
  final List<OwnedItem> owned;
}

enum PurchaseResult { success, insufficientFunds, alreadyOwned }

enum SaleResult { success, notOwned }
