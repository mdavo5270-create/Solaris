import 'package:flutter/material.dart';

import '../../../../core/format/money_format.dart';
import '../../data/models/patrimoine_models.dart';
import '../patrimoine_controller.dart';
import '../widgets/patrimoine_item_card.dart';
import '../widgets/patrimoine_widgets.dart';
import 'item_detail_screen.dart';

/// Catalogue d’une famille de véhicules (quatre écrans).
class VehicleCatalogScreen extends StatefulWidget {
  const VehicleCatalogScreen({
    super.key,
    required this.controller,
    required this.category,
  });

  final PatrimoineController controller;
  final PatrimoineCategory category;

  @override
  State<VehicleCatalogScreen> createState() => _VehicleCatalogScreenState();
}

class _VehicleCatalogScreenState extends State<VehicleCatalogScreen> {
  static const _all = 'Tous';
  String _tier = _all;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final items = widget.controller.itemsOf(widget.category);
    final tiers = [
      _all,
      ...{for (final item in items) item.tier},
    ];
    final query = _query.trim().toLowerCase();
    final visible = [
      for (final item in items)
        if ((_tier == _all || item.tier == _tier) &&
            item.name.toLowerCase().contains(query))
          item,
    ];
    return PatrimoineScaffold(
      title: 'Salle d’exposition · ${widget.category.title}',
      controller: widget.controller,
      builder: (context) => [
        PatrimoinePanel(
          child: FigureRow(
            'Compte courant',
            formatLira(widget.controller.balanceCents),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          initialValue: _query,
          onChanged: (value) => setState(() => _query = value),
          decoration: const InputDecoration(
            hintText: 'Rechercher un modèle',
            prefixIcon: Icon(Icons.search_rounded),
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final tier in tiers)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(tier),
                    selected: _tier == tier,
                    onSelected: (_) => setState(() => _tier = tier),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (visible.isEmpty)
          const EmptyState(
            icon: Icons.search_off_rounded,
            message: 'Aucun modèle ne correspond à votre recherche.',
          ),
        for (final item in visible)
          PatrimoineItemCard(
            key: ValueKey(item.id),
            item: item,
            onTap: () => openScreen(
              context,
              ItemDetailScreen(controller: widget.controller, item: item),
            ),
          ),
      ],
    );
  }
}
