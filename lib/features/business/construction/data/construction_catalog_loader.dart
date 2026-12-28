import 'dart:convert';

import 'package:flutter/services.dart';

import 'models/construction_models.dart';
import '../rules/construction_rules.dart';

class ConstructionCatalogLoader {
  const ConstructionCatalogLoader();

  Future<ConstructionCatalog> load() async {
    final source = await rootBundle.loadString(
      'assets/catalogs/construction.json',
    );
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Catalogue Construction invalide.');
    }
    final prices = decoded['unit_prices_lira'];
    final rawBuildings = decoded['buildings'];
    if (prices is! Map<String, dynamic> || rawBuildings is! List<dynamic>) {
      throw const FormatException('Prix ou bâtiments Construction absents.');
    }
    final catalog = ConstructionCatalog(
      unitPricesLira: {
        for (final resource in ConstructionResource.values)
          resource: _requiredInt(prices, resource.id),
      },
      creationCostLira: _requiredInt(decoded, 'creation_cost_lira'),
      renameCostLira: _requiredInt(decoded, 'rename_cost_lira'),
      closureRefundBps: _requiredInt(decoded, 'closure_refund_bps'),
      buildings: [
        for (final raw in rawBuildings)
          if (raw is Map<String, dynamic>)
            ConstructionBuilding(
              id: _requiredString(raw, 'id'),
              name: _requiredString(raw, 'name'),
              durationHours: _requiredInt(raw, 'duration_hours'),
              woodM3: _requiredInt(raw, 'wood_m3'),
              concreteM3: _requiredInt(raw, 'concrete_m3'),
              metalTons: _requiredInt(raw, 'metal_t'),
              builders: _requiredInt(raw, 'builders'),
              siteFeesLira: _requiredInt(raw, 'site_fees_lira'),
              totalCostLira: _requiredInt(raw, 'total_cost_lira'),
              salePriceLira: _requiredInt(raw, 'sale_price_lira'),
              profitLira: _requiredInt(raw, 'profit_lira'),
              unlockDelivered: _requiredInt(raw, 'unlock_delivered'),
              unlockCapitalizationLira: _requiredInt(
                raw,
                'unlock_capitalization_lira',
              ),
            )
          else
            throw const FormatException('Entrée du catalogue invalide.'),
      ],
    );
    ConstructionRules.validateCatalog(catalog);
    return catalog;
  }

  static int _requiredInt(Map<String, dynamic> values, String key) {
    final value = values[key];
    if (value is! int || value < 0) {
      throw FormatException('Valeur entière invalide pour "$key".');
    }
    return value;
  }

  static String _requiredString(Map<String, dynamic> values, String key) {
    final value = values[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Texte invalide pour "$key".');
    }
    return value;
  }
}
