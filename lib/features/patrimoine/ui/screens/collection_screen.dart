import 'package:flutter/material.dart';

import '../../data/models/patrimoine_models.dart';
import '../patrimoine_controller.dart';
import '../widgets/patrimoine_asset_visual.dart';
import '../widgets/patrimoine_item_card.dart';
import '../widgets/patrimoine_widgets.dart';
import 'item_detail_screen.dart';
import 'owned_vehicles_screen.dart';

/// Marché et collection personnelle d’une famille (six écrans).
class CollectionScreen extends StatefulWidget {
  const CollectionScreen({
    super.key,
    required this.controller,
    required this.category,
  });

  final PatrimoineController controller;
  final PatrimoineCategory category;

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  bool _mine = false;

  @override
  Widget build(BuildContext context) => PatrimoineScaffold(
    title: widget.category.title,
    controller: widget.controller,
    builder: (context) {
      final controller = widget.controller;
      final items = controller.itemsOf(widget.category);
      final owned = controller.ownedOf(widget.category);
      return [
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, label: Text('Marché')),
            ButtonSegment(value: true, label: Text('Ma collection')),
          ],
          selected: {_mine},
          onSelectionChanged: (value) => setState(() => _mine = value.first),
        ),
        const SizedBox(height: 14),
        Text('${owned.length} / ${items.length}'),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: items.isEmpty ? 0 : owned.length / items.length,
          minHeight: 8,
          borderRadius: BorderRadius.circular(8),
        ),
        const SizedBox(height: 16),
        if (!_mine)
          for (final item in items)
            PatrimoineItemCard(
              key: ValueKey(item.id),
              item: item,
              owned: controller.owns(item.id),
              onTap: () => openScreen(
                context,
                ItemDetailScreen(controller: controller, item: item),
              ),
            )
        else if (owned.isEmpty)
          EmptyState(
            icon: categoryIcon(widget.category),
            message: 'Votre collection est encore vide.',
            actionLabel: 'Voir le marché',
            onAction: () => setState(() => _mine = false),
          )
        else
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
