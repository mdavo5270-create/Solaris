import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/investissement/immobilier/application/immobilier_controller.dart';
import 'package:solaris/features/investissement/immobilier/catalog/property_definition.dart';
import 'package:solaris/features/investissement/immobilier/contracts/immo_models.dart';
import 'package:solaris/features/investissement/immobilier/contracts/immo_repository.dart';
import 'package:solaris/features/investissement/immobilier/immobilier_module.dart';
import 'package:solaris/features/investissement/immobilier/ui/screens/owned_property_screen.dart';
import 'package:solaris/features/investissement/immobilier/ui/screens/property_detail_screen.dart';
import 'package:solaris/features/investissement/investissement_shell.dart';

import 'immo_test_support.dart';

void main() {
  final catalog = loadCatalog();
  final villa = catalog[15];
  final unowned = catalog[17];

  Future<ImmobilierController> controller({_FakeRepository? repository}) async {
    final result = ImmobilierController(repository ?? _FakeRepository(catalog));
    await result.initialize(catalog);
    return result;
  }

  void usePhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(420, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('le marché ne propose jamais Vendre', (tester) async {
    usePhone(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: PropertyDetailScreen(
          controller: await controller(),
          property: unowned,
        ),
      ),
    );
    expect(find.text('Acheter'), findsOneWidget);
    expect(find.text('Vendre'), findsNothing);
  });

  testWidgets('Mon bien propose Améliorations et Vendre', (tester) async {
    usePhone(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: OwnedPropertyScreen(
          controller: await controller(),
          propertyId: villa.id,
        ),
      ),
    );
    expect(find.text('Améliorations (0/7)'), findsOneWidget);
    expect(find.text('Vendre'), findsOneWidget);
    expect(find.text('Acheter'), findsNothing);
    await tester.tap(find.text('Vendre'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Frais de vente (12 %)'), findsOneWidget);
    expect(find.textContaining('Montant net crédité'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
  });

  testWidgets('home deposits and withdraws with full-screen results', (
    tester,
  ) async {
    usePhone(tester);
    final immo = await controller(repository: _FakeRepository(catalog));
    await tester.pumpWidget(
      MaterialApp(home: ImmobilierModule(controller: immo)),
    );
    expect(find.text('Joueur'), findsOneWidget);
    expect(find.text('Compte ** 9012'), findsOneWidget);
    expect(find.text('Immobilier'), findsNothing);
    expect(find.text('Déposer'), findsNothing);
    expect(find.text('Retirer'), findsNothing);
    expect(find.text('Dépôt'), findsOneWidget);
    expect(find.text('Retrait'), findsOneWidget);
    expect(find.byTooltip('Services'), findsOneWidget);

    await tester.tap(find.text('Dépôt'));
    await tester.pumpAndSettle();
    expect(find.text('Montant à déposer'), findsOneWidget);
    expect(find.text('Solde Compte Courant'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '500');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Dépôt'));
    await tester.pumpAndSettle();
    expect(find.text('Opération réussie'), findsOneWidget);
    expect(find.textContaining('500,00 Lira'), findsOneWidget);
    await tester.tap(find.text('Retour à l’accueil'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Retrait'));
    await tester.pumpAndSettle();
    expect(find.text('Montant à retirer'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '100');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Retrait'));
    await tester.pumpAndSettle();
    expect(find.text('Opération réussie'), findsOneWidget);
    await tester.tap(find.text('Retour à l’accueil'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Services'));
    await tester.pumpAndSettle();
    expect(find.text('Mes cartes'), findsOneWidget);
    expect(find.text('Badges'), findsOneWidget);
    expect(find.text('Dépôt'), findsOneWidget);
    expect(find.text('Retrait'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('le sélecteur préserve l’état des onglets', (tester) async {
    usePhone(tester);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: InvestissementShell(
            bourseModule: _Counter(),
            immobilierModule: Text('page immo'),
            cryptoModule: Text('page crypto'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('0'));
    await tester.pump();
    await tester.tap(find.text('Immobilier'));
    await tester.pumpAndSettle();
    expect(find.text('page immo'), findsOneWidget);
    await tester.tap(find.text('Bourse'));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    expect(find.byTooltip('Retour'), findsNothing);
  });
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int _value = 0;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => setState(() => _value++),
    child: Text('$_value'),
  );
}

class _FakeRepository implements ImmoRepository {
  _FakeRepository(this.catalog);

  final List<PropertyDefinition> catalog;
  int _immoBalanceMinor = 0;
  int _checkingBalanceMinor = 100000000;

  @override
  Future<void> initialize(List<PropertyDefinition> catalog) async {}

  @override
  Future<ImmoSnapshot> load() async => ImmoSnapshot(
    balanceMinor: _immoBalanceMinor,
    checkingBalanceMinor: _checkingBalanceMinor,
    playerName: 'Joueur',
    accountName: 'Compte immobilier',
    accountNumber: '123456789012',
    catalog: catalog,
    owned: {
      'p16': OwnedProperty(
        property: catalog[15],
        purchasePriceMinor: catalog[15].priceMinor,
        upgrades: const {},
        upgradeSpendMinor: 0,
      ),
    },
    favorites: const {},
    badges: const {},
    selectedCardId: 'base',
    cardNumbers: const {'base': '1234567890123456'},
  );

  @override
  Future<ImmoResult> deposit(int amountMinor) async {
    if (amountMinor < 100) return ImmoResult.invalidAmount;
    if (amountMinor > _checkingBalanceMinor) {
      return ImmoResult.insufficientCheckingFunds;
    }
    _checkingBalanceMinor -= amountMinor;
    _immoBalanceMinor += amountMinor;
    return ImmoResult.done;
  }

  @override
  Future<ImmoResult> withdraw(int amountMinor) async {
    if (amountMinor < 100) return ImmoResult.invalidAmount;
    if (amountMinor > _immoBalanceMinor) return ImmoResult.insufficientFunds;
    _immoBalanceMinor -= amountMinor;
    _checkingBalanceMinor += amountMinor;
    return ImmoResult.done;
  }

  @override
  Future<ImmoResult> buy(String propertyId) async => ImmoResult.done;
  @override
  Future<ImmoResult> sell(String propertyId) async => ImmoResult.done;
  @override
  Future<ImmoResult> upgrade(String propertyId, String upgradeId) async =>
      ImmoResult.done;
  @override
  Future<void> toggleFavorite(String propertyId) async {}
  @override
  Future<ImmoResult> selectCard(String cardId) async => ImmoResult.done;
}
