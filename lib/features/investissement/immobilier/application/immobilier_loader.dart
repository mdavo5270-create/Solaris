import 'package:flutter/services.dart';

import '../catalog/property_catalog.dart';
import '../data/immo_dao.dart';
import 'immobilier_controller.dart';

class ImmobilierLoader {
  Future<ImmobilierController> load() async {
    final source = await rootBundle.loadString(
      'assets/catalogs/properties.json',
    );
    final controller = ImmobilierController(ImmoDao());
    await controller.initialize(parsePropertyCatalog(source));
    return controller;
  }
}
