import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/investissement/crypto/application/crypto_controller.dart';
import 'package:solaris/features/investissement/crypto/crypto_module.dart';
import 'package:solaris/features/investissement/investissement_shell.dart';
import 'package:solaris/features/investissement/crypto/ui/theme/crypto_theme.dart';
import 'package:solaris/features/investissement/crypto/ui/widgets/crypto_back_header.dart';
import 'package:solaris/features/investissement/crypto/ui/widgets/crypto_row_card.dart';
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
      MaterialApp(
        home: Scaffold(
          body: InvestissementShell(
            bourseModule: const SizedBox.shrink(),
            cryptoModule: CryptoModule(controller: controller),
          ),
          bottomNavigationBar: const Text('Barre de navigation Solaris'),
        ),
      ),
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
    await tester.tap(find.text('Crypto'));
    await tester.pump();
    await settle();
    expect(find.text('Compte Crypto'), findsOneWidget);
    expect(find.text('0,00 Lira'), findsOneWidget);
    expect(find.text('‹'), findsNothing);

    await tap(find.text('Dépôt'));
    await tester.enterText(find.byType(TextField), '50000');
    await tester.pump();
    await tap(find.widgetWithText(FilledButton, 'Dépôt'));
    expect(find.text('Opération réussie'), findsOneWidget);
    expect(find.textContaining('Solde Compte Crypto'), findsOneWidget);
    await tap(find.text('Retour à l’accueil'));

    await tap(find.text('Retrait'));
    await tester.enterText(find.byType(TextField), '12000');
    await tester.pump();
    await tap(find.widgetWithText(FilledButton, 'Retrait'));
    expect(find.text('Opération réussie'), findsOneWidget);
    await tap(find.text('Retour à l’accueil'));

    tester.view.physicalSize = const Size(900, 844);
    await tester.pump();
    await tap(find.text('Marché des\ncrypto-monnaies'));
    expect(find.text('Tout'), findsNothing);
    final selectedCoins = tester.widget<Material>(
      find.byKey(const ValueKey('crypto-market-tab-coins')),
    );
    expect(selectedCoins.color, CryptoColors.tabActive);
    expect(
      tester.getRect(find.text('Coins')).left,
      lessThan(tester.getRect(find.text('Tokens')).left),
    );
    expect(
      tester.getRect(find.text('Tokens')).left,
      lessThan(tester.getRect(find.text('Favoris')).left),
    );
    expect(
      tester.getRect(find.text('Favoris')).left,
      lessThan(tester.getRect(find.text('Packs BERM')).left),
    );
    expect(
      tester.getRect(find.text('Packs BERM')).left,
      lessThan(tester.getRect(find.text('NFT')).left),
    );
    final header = tester.getRect(find.byType(CryptoBackHeader));
    final filters = tester.getRect(
      find.byKey(const ValueKey('crypto-market-filters')),
    );
    final firstCrypto = tester.getRect(find.byType(CryptoRowCard).first);
    expect(header.left, filters.left);
    expect(header.right, filters.right);
    expect(firstCrypto.left, filters.left);
    expect(firstCrypto.right, filters.right);
    expect(firstCrypto.width, greaterThan(480));
    tester.view.physicalSize = const Size(390, 844);
    await tester.pump();
    await tap(find.text('Packs BERM'));
    await tap(find.text('Skin BERM 1'));
    expect(find.text('Achat hors-jeu indisponible'), findsOneWidget);
    expect(find.textContaining('Lira'), findsNothing);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Achat hors-jeu indisponible'),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('‹'));
    await settle();
    await tester.tap(find.text('‹'));
    await settle();
    await tap(find.text('Marché des\ncrypto-monnaies'));
    expect(find.text('Immobilier'), findsNothing);
    expect(find.text('Barre de navigation Solaris'), findsNothing);
    await tester.tap(find.text('‹'));
    await settle();
    expect(find.text('Immobilier'), findsOneWidget);
    await tap(find.text('Marché des\ncrypto-monnaies'));
    await tap(find.text('Bitcoin'));
    expect(find.text('Vendre'), findsNothing);
    await tap(find.text('☆'));
    expect(find.text('★'), findsOneWidget);
    await tap(find.text('Acheter'));
    await tester.tap(find.text('Quantité'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '0.0001');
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
