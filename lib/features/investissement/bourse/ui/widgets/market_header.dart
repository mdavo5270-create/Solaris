import 'package:flutter/material.dart';

import '../../catalog/catalog_validator.dart';

/// Recherche et filtre par secteur dans le catalogue des actions.
class MarketHeader extends StatelessWidget {
  const MarketHeader({
    super.key,
    required this.selectedGroup,
    required this.onGroup,
    required this.onQuery,
  });

  final String? selectedGroup;
  final ValueChanged<String?> onGroup;
  final ValueChanged<String> onQuery;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 4, 18, 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('market-search'),
          onChanged: onQuery,
          decoration: const InputDecoration(
            isDense: true,
            prefixIcon: Icon(Icons.search_rounded),
            hintText: 'Ticker ou nom',
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final group in <String?>[
                null,
                ...CatalogValidator.sectorGroups,
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(group ?? 'Tout'),
                    selected: selectedGroup == group,
                    onSelected: (_) => onGroup(group),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
