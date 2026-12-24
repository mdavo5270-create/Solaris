import 'package:flutter/material.dart';

import '../../application/immobilier_controller.dart';
import '../../catalog/property_definition.dart';
import '../immo_theme.dart';
import '../widgets/immo_widgets.dart';

/// Écran 11 : détail d’un bien du marché (achat uniquement).
class PropertyDetailScreen extends StatelessWidget {
  const PropertyDetailScreen({
    super.key,
    required this.controller,
    required this.property,
  });

  final ImmobilierController controller;
  final PropertyDefinition property;

  Widget _feature(String value, String label) => Expanded(
    child: Column(
      children: [
        Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
        Text(
          label,
          style: const TextStyle(color: ImmoColors.muted, fontSize: 11),
        ),
      ],
    ),
  );

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(text, style: const TextStyle(fontWeight: FontWeight.w800)),
  );

  @override
  Widget build(BuildContext context) => ImmoPage(
    controller: controller,
    title: 'Détail du bien',
    builder: (context, snapshot) {
      final owned = snapshot.owned.containsKey(property.id);
      return Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SizedBox(
                  height: 200,
                  child: PropertyArt(variant: property.rank),
                ),
                const SizedBox(height: 12),
                Text(
                  property.name,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                PriceText(snapshot.marketPriceMinor(property), size: 22),
                Text(
                  '⌖ ${property.location}',
                  style: const TextStyle(color: ImmoColors.muted),
                ),
                const Divider(height: 24),
                Row(
                  children: [
                    _feature('${property.bedrooms}', 'Chambres'),
                    _feature('${property.bathrooms}', 'Bains'),
                    _feature('${property.areaM2}', 'm²'),
                    if (property.garages != null)
                      _feature('${property.garages}', 'Garage'),
                  ],
                ),
                const Divider(height: 24),
                _heading('À propos du bien'),
                Text(
                  property.about,
                  style: const TextStyle(color: ImmoColors.muted),
                ),
                _heading('Équipements'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final amenity in property.amenities)
                      Chip(label: Text(amenity)),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: ImmoButton(
              label: owned ? 'Déjà possédé' : 'Acheter',
              onPressed: owned
                  ? null
                  : () async {
                      final result = await controller.buy(property.id);
                      if (context.mounted) {
                        showImmoMessage(context, result.message);
                      }
                    },
            ),
          ),
        ],
      );
    },
  );
}
