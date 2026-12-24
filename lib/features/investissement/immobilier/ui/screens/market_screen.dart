import 'package:flutter/material.dart';

import '../../../../../core/format/money_format.dart';
import '../../application/immobilier_controller.dart';
import '../../catalog/property_definition.dart';
import '../../rules/market_query.dart';
import '../immo_theme.dart';
import '../widgets/immo_widgets.dart';
import '../widgets/property_row.dart';
import 'property_detail_screen.dart';

/// Marché organisé en sept groupes accessibles sans déblocage.
class MarketScreen extends StatelessWidget {
  const MarketScreen({super.key, required this.controller});

  final ImmobilierController controller;

  @override
  Widget build(BuildContext context) => ImmoPage(
    controller: controller,
    title: 'Marché de l’immobilier',
    builder: (context, snapshot) => SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          for (final group in immoMarketGroups)
            Builder(
              builder: (context) {
                final properties = propertiesForTier(
                  snapshot.catalog,
                  group.tier,
                );
                final ownedCount = properties
                    .where(
                      (property) => snapshot.owned.containsKey(property.id),
                    )
                    .length;
                final prices =
                    properties.map((property) => property.priceMinor).toList()
                      ..sort();
                return ImmoTile(
                  onTap: () => pushImmo(
                    context,
                    MarketTierScreen(
                      controller: controller,
                      group: group,
                      properties: properties,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '$ownedCount / ${properties.length} possédés',
                        style: const TextStyle(color: ImmoColors.muted),
                      ),
                      if (prices.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Prix : ${formatLira(prices.first)} – '
                          '${formatLira(prices.last)}',
                          style: const TextStyle(color: ImmoColors.price),
                        ),
                      ],
                      const SizedBox(height: 4),
                      const Align(
                        alignment: Alignment.centerRight,
                        child: Icon(Icons.chevron_right_rounded),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    ),
  );
}

class MarketTierScreen extends StatelessWidget {
  const MarketTierScreen({
    super.key,
    required this.controller,
    required this.group,
    required this.properties,
  });

  final ImmobilierController controller;
  final ImmoMarketGroup group;
  final List<PropertyDefinition> properties;

  @override
  Widget build(BuildContext context) => ImmoPage(
    controller: controller,
    title: group.title,
    builder: (context, snapshot) => properties.isEmpty
        ? const Center(child: Text('Aucun bien dans ce groupe.'))
        : ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: properties.length,
            itemBuilder: (context, index) {
              final property = properties[index];
              final owned = snapshot.owned.containsKey(property.id);
              return PropertyRow(
                key: ValueKey(property.id),
                property: property,
                priceMinor: property.priceMinor,
                details:
                    '${property.bedrooms} ch. · ${property.bathrooms} bains · '
                    '${property.areaM2} m²${owned ? ' · Possédé' : ''}',
                favorite: snapshot.favorites.contains(property.id),
                onToggleFavorite: () => controller.toggleFavorite(property.id),
                onTap: () => pushImmo(
                  context,
                  PropertyDetailScreen(
                    controller: controller,
                    property: property,
                  ),
                ),
              );
            },
          ),
  );
}
