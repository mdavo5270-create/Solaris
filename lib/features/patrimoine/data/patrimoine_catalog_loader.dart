import 'dart:convert';

import 'package:flutter/services.dart';

import 'models/patrimoine_models.dart';

class PatrimoineCatalogLoader {
  PatrimoineCatalogLoader({AssetBundle? bundle})
    : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  static String assetPath(PatrimoineCategory category) =>
      'assets/catalog/patrimoine/${category.file}.json';

  static List<CatalogItem> parse(String source) => [
    for (final entry in jsonDecode(source) as List<Object?>)
      CatalogItem.fromJson(entry! as Map<String, Object?>),
  ];

  Future<List<CatalogItem>> load() async {
    final items = <CatalogItem>[];
    for (final category in PatrimoineCategory.values) {
      items.addAll(parse(await _bundle.loadString(assetPath(category))));
    }
    return List.unmodifiable(items);
  }
}
