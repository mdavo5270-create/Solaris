import 'package:flutter/material.dart';

import '../../../../../core/format/money_format.dart';
import '../../application/immobilier_controller.dart';
import '../immo_theme.dart';
import '../widgets/immo_widgets.dart';
import '../widgets/property_row.dart';
import 'owned_property_screen.dart';

/// Écran 10 : mes biens immobiliers.
class MyPropertiesScreen extends StatelessWidget {
  const MyPropertiesScreen({super.key, required this.controller});

  final ImmobilierController controller;

  static String _total(BigInt minor) => minor.isValidInt
      ? formatLira(minor.toInt())
      : '${minor ~/ BigInt.from(100)} Lira';

  @override
  Widget build(BuildContext context) => ImmoPage(
    controller: controller,
    title: 'Mes biens immobiliers',
    builder: (context, snapshot) {
      if (snapshot.owned.isEmpty) {
        return const Center(child: Text('Vous ne possédez aucun bien.'));
      }
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              'Patrimoine : ${_total(snapshot.totalValueMinor)}',
              style: const TextStyle(color: ImmoColors.muted),
            ),
          ),
          for (final item in snapshot.owned.values)
            PropertyRow(
              property: item.property,
              priceMinor: item.valueMinor,
              details: 'Loyer : ${formatLira(snapshot.rentOf(item))} / mois',
              favorite: snapshot.favorites.contains(item.property.id),
              onToggleFavorite: () =>
                  controller.toggleFavorite(item.property.id),
              onTap: () => pushImmo(
                context,
                OwnedPropertyScreen(
                  controller: controller,
                  propertyId: item.property.id,
                ),
              ),
            ),
        ],
      );
    },
  );
}
