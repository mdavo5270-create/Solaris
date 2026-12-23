import '../catalog/property_definition.dart';
import 'immo_math.dart';

enum MarketSort {
  priceAsc('Prix ↑'),
  priceDesc('Prix ↓'),
  rentDesc('Loyer ↓');

  const MarketSort(this.label);

  final String label;
}

/// Filtre Tout / Favoris / Palier puis tri.
List<PropertyDefinition> queryMarket(
  List<PropertyDefinition> catalog, {
  required Set<String> favorites,
  bool favoritesOnly = false,
  int? tier,
  MarketSort sort = MarketSort.priceAsc,
}) {
  final result = [
    for (final property in catalog)
      if ((!favoritesOnly || favorites.contains(property.id)) &&
          (tier == null || property.tier == tier))
        property,
  ];
  result.sort(
    (a, b) => switch (sort) {
      MarketSort.priceAsc => a.priceMinor.compareTo(b.priceMinor),
      MarketSort.priceDesc => b.priceMinor.compareTo(a.priceMinor),
      MarketSort.rentDesc => monthlyRentMinor(
        b.priceMinor,
      ).compareTo(monthlyRentMinor(a.priceMinor)),
    },
  );
  return result;
}
