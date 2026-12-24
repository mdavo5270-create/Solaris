import 'package:flutter/material.dart';

import '../../../../core/format/money_format.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/models/patrimoine_models.dart';
import '../../rules/patrimoine_rules.dart';
import '../patrimoine_controller.dart';
import '../widgets/patrimoine_asset_visual.dart';
import '../widgets/patrimoine_widgets.dart';
import 'collection_screen.dart';
import 'owned_vehicles_screen.dart';
import 'showroom_screen.dart';

class PatrimoineHomeScreen extends StatelessWidget {
  const PatrimoineHomeScreen({super.key, required this.controller});

  final PatrimoineController controller;

  @override
  Widget build(BuildContext context) => PatrimoineScaffold(
    title: 'Patrimoine',
    controller: controller,
    builder: (context) {
      final vehicles = PatrimoineCategory.ofKind(PatrimoineKind.vehicle);
      final modelCount = controller.catalog
          .where((item) => item.category.kind == PatrimoineKind.vehicle)
          .length;
      return [
        _Summary(controller),
        const SectionTitle('Mes véhicules'),
        _Grid(
          extent: 150,
          children: [
            for (final category in vehicles)
              _Tile(
                category: category,
                title: category.ownedTitle,
                caption: _held(controller.ownedOf(category).length),
                onTap: () => openScreen(
                  context,
                  OwnedVehiclesScreen(
                    controller: controller,
                    category: category,
                  ),
                ),
              ),
          ],
        ),
        const SectionTitle('Salle d’exposition'),
        PatrimoinePanel(
          accent: AppColors.gold,
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(
                height: 170,
                child: PatrimoineAssetVisual(
                  category: PatrimoineCategory.voiture,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '$modelCount modèles : voitures, aéronefs, yachts et motos',
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () =>
                    openScreen(context, ShowroomScreen(controller: controller)),
                child: const Text('Entrer'),
              ),
            ],
          ),
        ),
        const SectionTitle('Mes collections'),
        _Grid(
          extent: 176,
          children: [
            for (final category in PatrimoineCategory.ofKind(
              PatrimoineKind.collection,
            ))
              _collectionTile(context, category),
          ],
        ),
      ];
    },
  );

  static String _held(int count) => '$count détenu${count > 1 ? 's' : ''}';

  Widget _collectionTile(BuildContext context, PatrimoineCategory category) {
    final held = controller.ownedOf(category);
    // Badge : la rareté la plus haute détenue.
    const order = ['rare', 'epique', 'legendaire', 'mythique'];
    var best = -1;
    for (final owned in held) {
      final index = order.indexOf(controller.item(owned.itemId)?.rarity ?? '');
      if (index > best) best = index;
    }
    final rarity = best < 0 ? null : order[best];
    return _Tile(
      category: category,
      title: category.title,
      rarity: rarity ?? 'commun',
      caption: '${held.length} / ${controller.itemsOf(category).length}',
      badge: rarity == null ? 'À découvrir' : rarityLabel(rarity),
      onTap: () => openScreen(
        context,
        CollectionScreen(controller: controller, category: category),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary(this.controller);

  final PatrimoineController controller;

  @override
  Widget build(BuildContext context) => PatrimoinePanel(
    accent: AppColors.gold,
    padding: const EdgeInsets.all(18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Valeur estimée à la revente',
          style: TextStyle(color: AppColors.muted),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            formatLira(PatrimoineRules.totalResaleCents(controller.owned)),
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              color: AppColors.gold,
            ),
          ),
        ),
        const Divider(height: 24),
        FigureRow('Biens détenus', '${controller.owned.length}'),
        FigureRow('Compte courant', formatLira(controller.balanceCents)),
      ],
    ),
  );
}

class _Grid extends StatelessWidget {
  const _Grid({required this.children, required this.extent});

  final List<Widget> children;
  final double extent;

  @override
  Widget build(BuildContext context) => GridView(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    padding: EdgeInsets.zero,
    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 2,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      mainAxisExtent: extent,
    ),
    children: children,
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.category,
    required this.title,
    required this.caption,
    required this.onTap,
    this.rarity = 'legendaire',
    this.badge,
  });

  final PatrimoineCategory category;
  final String title;
  final String caption;
  final VoidCallback onTap;
  final String rarity;
  final String? badge;

  @override
  Widget build(BuildContext context) => PatrimoinePanel(
    onTap: onTap,
    padding: const EdgeInsets.all(10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: SizedBox(
            width: double.infinity,
            child: PatrimoineAssetVisual(category: category, rarity: rarity),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        Text(
          caption,
          maxLines: 1,
          style: const TextStyle(color: AppColors.muted, fontSize: 12),
        ),
        if (badge != null)
          Text(
            badge!,
            maxLines: 1,
            style: TextStyle(color: rarityColor(rarity), fontSize: 12),
          ),
      ],
    ),
  );
}
