import '../catalog/property_definition.dart';

class ImmoMarketGroup {
  const ImmoMarketGroup(this.tier, this.title, this.expectedCount);

  final int tier;
  final String title;
  final int expectedCount;
}

const List<ImmoMarketGroup> immoMarketGroups = [
  ImmoMarketGroup(1, 'Palier 1 — Studios & débuts', 18),
  ImmoMarketGroup(2, 'Palier 2 — Appartements & villas', 19),
  ImmoMarketGroup(3, 'Palier 3 — Penthouses & prestige', 19),
  ImmoMarketGroup(4, 'Palier 4 — Hôtels particuliers & villas de stars', 18),
  ImmoMarketGroup(5, 'Palier 5 — Palais & châteaux', 17),
  ImmoMarketGroup(6, 'Palier 6 — Îles privées & tours', 15),
  ImmoMarketGroup(7, 'Palier 7 — Gratte-ciel', 14),
];

List<PropertyDefinition> propertiesForTier(
  List<PropertyDefinition> catalog,
  int tier,
) => catalog.where((property) => property.tier == tier).toList();
