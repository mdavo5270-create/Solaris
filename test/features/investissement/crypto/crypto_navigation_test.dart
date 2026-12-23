import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/investissement/crypto/application/crypto_controller.dart';
import 'package:solaris/features/investissement/crypto/crypto_module.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'crypto_test_support.dart';

void main() {
  testWidgets('parcours dépôt → achat → vente sur un écran 390×844', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    late Harness h;
    late CryptoController controller;
    await tester.runAsync(() async {
      h = await openHarness(factory: databaseFactoryFfiNoIsolate);
    });
    controller = CryptoController(h.service);
    await tester.pumpWidget(
      MaterialApp(home: CryptoModule(controller: controller)),
    );

    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder.last);
      await tester.pump();
      await tester.tap(finder.last);
      await settle();
    }

    await settle();
    expect(find.text('Compte Crypto'), findsOneWidget);
    expect(find.text('₤ 0.00'), findsOneWidget);

    await tap(find.text('Déposer'));
    await tester.enterText(find.byType(TextField), '50000');
    await tester.pump();
    await tap(find.widgetWithText(FilledButton, 'Déposer'));
    expect(find.text('Opération réussie'), findsOneWidget);
    await tap(find.text('Retour à l’accueil'));

    await tap(find.text('Marché des\ncrypto-monnaies'));
    await tap(find.text('Bitcoin'));
    expect(find.text('Vendre'), findsNothing);
    await tap(find.text('☆'));
    expect(find.text('★'), findsOneWidget);
    await tap(find.text('Acheter'));
    await tester.enterText(find.byType(TextField), '1000');
    await tester.pump();
    await tap(find.text('Confirmer l’achat'));
    expect(find.text('Récapitulatif'), findsOneWidget);
    await tap(find.text('Confirmer l’achat'));
    expect(find.text('Opération réussie'), findsOneWidget);

    await tap(find.text('Voir mes cryptos'));
    await tap(find.text('Bitcoin'));
    await tap(find.text('Vendre'));
    await tester.enterText(find.byType(TextField), '0.001');
    await tester.pump();
    await tap(find.text('Confirmer la vente'));
    h.clock.advance(const Duration(seconds: 31));
    await tap(find.text('Confirmer la vente'));
    expect(find.textContaining('Prix expiré.'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
}
