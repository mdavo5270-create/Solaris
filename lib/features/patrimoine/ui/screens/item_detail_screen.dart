import 'package:flutter/material.dart';

import '../../../../core/format/money_format.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/models/patrimoine_models.dart';
import '../../rules/patrimoine_rules.dart';
import '../patrimoine_controller.dart';
import '../widgets/patrimoine_asset_visual.dart';
import '../widgets/patrimoine_dialogs.dart';
import '../widgets/patrimoine_widgets.dart';

class ItemDetailScreen extends StatelessWidget {
  const ItemDetailScreen({
    super.key,
    required this.controller,
    required this.item,
  });

  final PatrimoineController controller;
  final CatalogItem item;

  @override
  Widget build(BuildContext context) => PatrimoineScaffold(
    title: item.category.title,
    controller: controller,
    builder: (context) {
      final kind = item.category.kind;
      final locked =
          kind == PatrimoineKind.collection && controller.owns(item.id);
      final remaining = controller.balanceCents - item.priceCents;
      return [
        SizedBox(
          height: 240,
          child: PatrimoineAssetVisual(
            category: item.category,
            rarity: item.rarity,
            imageAsset: item.imageAsset,
            radius: 20,
          ),
        ),
        const SizedBox(height: 18),
        Text(item.brand, style: const TextStyle(color: AppColors.muted)),
        Text(
          item.name,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          '${kind == PatrimoineKind.vehicle ? item.tier : rarityLabel(item.rarity)}'
          '  ★ ${item.rating.toStringAsFixed(1).replaceAll('.', ',')}',
          style: TextStyle(color: rarityColor(item.rarity)),
        ),
        if (item.description.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(item.description),
        ],
        for (final spec in item.specs.entries)
          FigureRow(spec.key, '${spec.value}'),
        const SizedBox(height: 16),
        PatrimoinePanel(
          child: Column(
            children: [
              FigureRow(
                'Prix d’achat',
                formatLira(item.priceCents),
                color: AppColors.gold,
              ),
              FigureRow(
                'Revente estimée (−${discountPercent(kind)} %)',
                formatLira(
                  PatrimoineRules.resaleValueCents(item.priceCents, kind),
                ),
              ),
              FigureRow('Compte courant', formatLira(controller.balanceCents)),
              if (!locked)
                FigureRow(
                  'Solde après achat',
                  remaining < 0 ? 'Solde insuffisant' : formatLira(remaining),
                  color: remaining < 0
                      ? AppColors.negative
                      : AppColors.positive,
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: locked ? null : () => buyFlow(context, controller, item),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
          child: Text(locked ? 'Possédé' : 'Acheter'),
        ),
      ];
    },
  );
}
