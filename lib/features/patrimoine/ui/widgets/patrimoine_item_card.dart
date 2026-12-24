import 'package:flutter/material.dart';

import '../../../../core/format/money_format.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/models/patrimoine_models.dart';
import 'patrimoine_asset_visual.dart';
import 'patrimoine_widgets.dart';

class PatrimoineItemCard extends StatelessWidget {
  const PatrimoineItemCard({
    super.key,
    required this.item,
    required this.onTap,
    this.owned = false,
    this.footer,
  });

  final CatalogItem item;
  final VoidCallback onTap;
  final bool owned;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final vehicle = item.category.kind == PatrimoineKind.vehicle;
    final color = rarityColor(item.rarity);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: PatrimoinePanel(
        onTap: onTap,
        accent: vehicle ? null : color,
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 132,
              child: PatrimoineAssetVisual(
                category: item.category,
                rarity: item.rarity,
                imageAsset: item.imageAsset,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.brand,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _Badge(
                        vehicle ? item.tier : rarityLabel(item.rarity),
                        color,
                      ),
                      Text(
                        '★ ${item.rating.toStringAsFixed(1).replaceAll('.', ',')}',
                        style: const TextStyle(color: AppColors.gold),
                      ),
                      if (owned) const _Badge('Possédé', AppColors.positive),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    formatLira(item.priceCents),
                    style: const TextStyle(
                      color: AppColors.gold,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  ?footer,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.label, this.color);

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.13),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
    ),
  );
}
