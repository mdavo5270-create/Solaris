import 'dart:convert';

import 'property_definition.dart';

/// Lit et valide `assets/catalogs/properties.json`.
List<PropertyDefinition> parsePropertyCatalog(String source) {
  final json = jsonDecode(source) as Map<String, Object?>;
  if (json['schemaVersion'] != 1) {
    throw const FormatException('Version du catalogue immobilier inconnue');
  }
  final properties = [
    for (final item in json['properties']! as List<Object?>)
      PropertyDefinition.fromJson(item! as Map<String, Object?>),
  ];
  final ids = <String>{};
  for (final property in properties) {
    if (!ids.add(property.id) ||
        property.priceMinor <= 0 ||
        property.tier < 1 ||
        property.tier > 7) {
      throw FormatException('Bien invalide : ${property.id}');
    }
  }
  if (properties.isEmpty) {
    throw const FormatException('Catalogue immobilier vide');
  }
  return List.unmodifiable(properties);
}
