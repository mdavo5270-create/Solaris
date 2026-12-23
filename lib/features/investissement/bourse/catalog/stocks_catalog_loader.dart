import 'dart:convert';

import 'package:flutter/services.dart';

import 'stock_definition.dart';

class StocksCatalogLoader {
  const StocksCatalogLoader();

  Future<List<StockDefinition>> load() async {
    final source = await rootBundle.loadString('assets/catalogs/stocks.json');
    final json = jsonDecode(source) as Map<String, dynamic>;
    if (json['schemaVersion'] != 2) {
      throw const FormatException(
        'Le catalogue des actions doit utiliser le schéma version 2.',
      );
    }
    final entries = json['stocks'] as List<dynamic>;
    return entries
        .map((entry) => StockDefinition.fromJson(entry as Map<String, dynamic>))
        .toList(growable: false);
  }
}
