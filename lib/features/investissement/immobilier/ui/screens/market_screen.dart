import 'package:flutter/material.dart';

import '../../application/immobilier_controller.dart';
import '../../rules/market_query.dart';
import '../widgets/immo_widgets.dart';
import '../widgets/property_row.dart';
import 'property_detail_screen.dart';

/// Écran 9 : marché de l’immobilier.
class MarketScreen extends StatefulWidget {
  const MarketScreen({super.key, required this.controller});

  final ImmobilierController controller;

  @override
  State<MarketScreen> createState() => _MarketScreenState();
}

class _MarketScreenState extends State<MarketScreen> {
  bool _favoritesOnly = false;
  int? _tier;
  MarketSort _sort = MarketSort.priceAsc;

  Widget _chip(String label, bool selected, VoidCallback onSelected) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(onSelected),
    ),
  );

  Widget _bar(List<Widget> chips) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Row(children: chips),
  );

  @override
  Widget build(BuildContext context) => ImmoPage(
    controller: widget.controller,
    title: 'Marché de l’immobilier',
    builder: (context, snapshot) {
      final properties = queryMarket(
        snapshot.catalog,
        favorites: snapshot.favorites,
        favoritesOnly: _favoritesOnly,
        tier: _tier,
        sort: _sort,
      );
      return Column(
        children: [
          _bar([
            _chip('Tout', !_favoritesOnly && _tier == null, () {
              _favoritesOnly = false;
              _tier = null;
            }),
            _chip('Favoris', _favoritesOnly, () {
              _favoritesOnly = true;
              _tier = null;
            }),
            for (var tier = 1; tier <= 7; tier++)
              _chip('Palier $tier', _tier == tier, () {
                _favoritesOnly = false;
                _tier = tier;
              }),
          ]),
          _bar([
            for (final sort in MarketSort.values)
              _chip(sort.label, _sort == sort, () => _sort = sort),
          ]),
          Expanded(
            child: properties.isEmpty
                ? const Center(child: Text('Aucun bien à afficher.'))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: properties.length,
                    itemBuilder: (context, index) {
                      final property = properties[index];
                      final owned = snapshot.owned.containsKey(property.id);
                      return PropertyRow(
                        key: ValueKey(property.id),
                        property: property,
                        priceMinor: property.priceMinor,
                        details:
                            '${property.bedrooms} ch. · ${property.bathrooms} bains · '
                            '${property.areaM2} m²${owned ? ' · Possédé' : ''}',
                        favorite: snapshot.favorites.contains(property.id),
                        onToggleFavorite: () =>
                            widget.controller.toggleFavorite(property.id),
                        onTap: () => pushImmo(
                          context,
                          PropertyDetailScreen(
                            controller: widget.controller,
                            property: property,
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      );
    },
  );
}
