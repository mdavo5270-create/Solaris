import 'package:flutter/material.dart';

import '../../../../core/format/money_format.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/models/patrimoine_models.dart';
import '../../rules/patrimoine_rules.dart';
import '../patrimoine_controller.dart';
import '../widgets/patrimoine_asset_visual.dart';
import '../widgets/patrimoine_dialogs.dart';
import '../widgets/patrimoine_item_card.dart';
import '../widgets/patrimoine_widgets.dart';
import 'item_detail_screen.dart';
import 'showroom_screen.dart';

String formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';

/// Carte d’un bien détenu avec son bouton de revente.
class OwnedCard extends StatelessWidget {
  const OwnedCard({super.key, required this.controller, required this.owned});

  final PatrimoineController controller;
  final OwnedItem owned;

  @override
  Widget build(BuildContext context) {
    final item = controller.item(owned.itemId);
    if (item == null) return const SizedBox.shrink();
    return PatrimoineItemCard(
      item: item,
      owned: true,
      onTap: () => openScreen(
        context,
        ItemDetailScreen(controller: controller, item: item),
      ),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(height: 22),
          FigureRow('Prix payé', formatLira(owned.purchasePriceCents)),
          FigureRow(
            'Revente (−${discountPercent(owned.category.kind)} %)',
            formatLira(
              PatrimoineRules.resaleValueCents(
                owned.purchasePriceCents,
                owned.category.kind,
              ),
            ),
          ),
          FigureRow('Acheté le', formatDate(owned.purchasedAt)),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => sellFlow(context, controller, owned),
            child: const Text('Revendre'),
          ),
        ],
      ),
    );
  }
}

/// Garage, Aéronefs, Yachts et Motos détenus (quatre écrans).
class OwnedVehiclesScreen extends StatelessWidget {
  const OwnedVehiclesScreen({
    super.key,
    required this.controller,
    required this.category,
  });

  final PatrimoineController controller;
  final PatrimoineCategory category;

  @override
  Widget build(BuildContext context) => PatrimoineScaffold(
    title: category.ownedTitle,
    controller: controller,
    builder: (context) {
      final owned = controller.ownedOf(category);
      if (owned.isEmpty) {
        return [
          EmptyState(
            icon: categoryIcon(category),
            message: 'Vos achats apparaîtront ici.',
            actionLabel: 'Visiter la salle d’exposition',
            onAction: () =>
                openScreen(context, ShowroomScreen(controller: controller)),
          ),
        ];
      }
      return [
        PatrimoinePanel(
          accent: AppColors.gold,
          child: Column(
            children: [
              FigureRow('Biens dans le parc', '${owned.length}'),
              FigureRow(
                'Valeur de revente',
                formatLira(PatrimoineRules.totalResaleCents(owned)),
                color: AppColors.gold,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (final item in owned)
          OwnedCard(
            key: ValueKey(item.id),
            controller: controller,
            owned: item,
          ),
      ];
    },
  );
}
