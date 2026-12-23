import 'package:flutter/material.dart';

import '../../catalog/property_definition.dart';
import '../immo_theme.dart';
import 'immo_widgets.dart';

class PropertyRow extends StatelessWidget {
  const PropertyRow({
    super.key,
    required this.property,
    required this.priceMinor,
    required this.details,
    required this.favorite,
    required this.onTap,
    required this.onToggleFavorite,
  });

  final PropertyDefinition property;
  final int priceMinor;
  final String details;
  final bool favorite;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) => ImmoTile(
    onTap: onTap,
    child: Row(
      children: [
        SizedBox(
          width: 90,
          height: 80,
          child: PropertyArt(variant: property.rank),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                property.name,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              Text(
                property.location,
                style: const TextStyle(color: ImmoColors.muted, fontSize: 12),
              ),
              PriceText(priceMinor),
              Text(
                details,
                style: const TextStyle(color: ImmoColors.muted, fontSize: 12),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: favorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
          onPressed: onToggleFavorite,
          icon: Icon(
            favorite ? Icons.favorite : Icons.favorite_border,
            color: ImmoColors.gold,
          ),
        ),
      ],
    ),
  );
}
