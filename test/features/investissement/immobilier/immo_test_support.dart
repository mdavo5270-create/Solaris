import 'dart:io';

import 'package:solaris/features/investissement/immobilier/catalog/property_catalog.dart';
import 'package:solaris/features/investissement/immobilier/catalog/property_definition.dart';

List<PropertyDefinition> loadCatalog() => parsePropertyCatalog(
  File('assets/catalogs/properties.json').readAsStringSync(),
);
