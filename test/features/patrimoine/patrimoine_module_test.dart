import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/theme/app_theme.dart';
import 'package:solaris/features/patrimoine/data/models/patrimoine_models.dart';
import 'package:solaris/features/patrimoine/data/patrimoine_catalog_loader.dart';
import 'package:solaris/features/patrimoine/data/patrimoine_repository.dart';
import 'package:solaris/features/patrimoine/patrimoine_module.dart';
import 'package:solaris/features/patrimoine/ui/patrimoine_controller.dart';

class _FakeStore implements PatrimoineStore {
  @override
  Future<PatrimoineSnapshot> read() async =>
      const PatrimoineSnapshot(balanceCents: 100000000, owned: []);

  @override
  Future<PurchaseResult> buy(CatalogItem item) async => PurchaseResult.success;

  @override
  Future<SaleResult> sell(String ownedItemId) async => SaleResult.success;
}

void main() {
  testWidgets('accueil, salle d’exposition et collection', (tester) async {
    tester.view.physicalSize = const Size(480, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final controller = PatrimoineController(
      catalog: [
        for (final category in PatrimoineCategory.values)
          ...PatrimoineCatalogLoader.parse(
            File(
              PatrimoineCatalogLoader.assetPath(category),
            ).readAsStringSync(),
          ),
      ],
      store: _FakeStore(),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: PatrimoineModule(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mes véhicules'), findsOneWidget);
    expect(find.text('Mes collections'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Entrer'));
    await tester.pumpAndSettle();
    expect(find.text('Voitures · 70'), findsOneWidget);
    expect(find.text('Motos · 35'), findsOneWidget);

    await tester.tap(find.text('Voitures · 70'));
    await tester.pumpAndSettle();
    expect(find.text('Dacia Sandero'), findsOneWidget);
    await tester.tap(find.text('Dacia Sandero'));
    await tester.pumpAndSettle();
    expect(find.text('Acheter'), findsOneWidget);
    expect(tester.takeException(), isNull);

    for (var i = 0; i < 3; i++) {
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Timbres'));
    await tester.pumpAndSettle();
    expect(find.text('Ma collection'), findsOneWidget);
    expect(find.text('0 / 18'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
