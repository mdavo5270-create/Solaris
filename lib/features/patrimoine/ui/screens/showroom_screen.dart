import 'package:flutter/material.dart';

import '../../../../core/format/money_format.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/models/patrimoine_models.dart';
import '../patrimoine_controller.dart';
import '../widgets/patrimoine_asset_visual.dart';
import '../widgets/patrimoine_widgets.dart';
import 'vehicle_catalog_screen.dart';

class ShowroomScreen extends StatelessWidget {
  const ShowroomScreen({super.key, required this.controller});

  final PatrimoineController controller;

  @override
  Widget build(BuildContext context) => PatrimoineScaffold(
    title: 'Salle d’exposition',
    controller: controller,
    builder: (context) => [
      for (final category in PatrimoineCategory.ofKind(PatrimoineKind.vehicle))
        _card(context, category),
    ],
  );

  Widget _card(BuildContext context, PatrimoineCategory category) {
    final prices = [
      for (final item in controller.itemsOf(category)) item.priceCents,
    ]..sort();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: PatrimoinePanel(
        onTap: () => openScreen(
          context,
          VehicleCatalogScreen(controller: controller, category: category),
        ),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 140,
              child: PatrimoineAssetVisual(category: category),
            ),
            const SizedBox(height: 12),
            Text(
              '${category.title} · ${prices.length}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            if (prices.isNotEmpty)
              Text(
                'De ${formatLira(prices.first)} à ${formatLira(prices.last)}',
                style: const TextStyle(color: AppColors.muted),
              ),
          ],
        ),
      ),
    );
  }
}
