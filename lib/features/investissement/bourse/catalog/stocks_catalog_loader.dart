import 'dart:convert';

import 'package:flutter/services.dart';

import 'stock_definition.dart';

class StocksCatalogLoader {
  const StocksCatalogLoader();

  Future<List<StockDefinition>> load() async {
    final source = await rootBundle.loadString('assets/catalogs/stocks.json');
    final json = jsonDecode(source) as Map<String, dynamic>;
    if (json['schemaVersion'] != 1) {
      throw const FormatException('Unsupported stocks catalog schema');
    }
    final entries = json['stocks'] as List<dynamic>;
    return entries
        .map((entry) =>
            StockDefinition.fromJson(entry as Map<String, dynamic>))
        .toList(growable: false);
  }
}
