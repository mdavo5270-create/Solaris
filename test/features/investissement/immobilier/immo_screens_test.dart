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

  Future<ImmobilierController> controller() async {
    final result = ImmobilierController(_FakeRepository(catalog));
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

  testWidgets('l’accueil affiche les données et ouvre les Services', (
    tester,
  ) async {
    usePhone(tester);
    final immo = await controller();
    await tester.pumpWidget(
      MaterialApp(home: ImmobilierModule(controller: immo)),
    );
    expect(find.text('Joueur'), findsOneWidget);
    expect(find.text('Compte ** 9012'), findsOneWidget);
    await tester.tap(find.byTooltip('Services'));
    await tester.pumpAndSettle();
    expect(find.text('Mes cartes'), findsOneWidget);
    expect(find.text('Badges'), findsOneWidget);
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

  @override
  Future<void> initialize(List<PropertyDefinition> catalog) async {}

  @override
  Future<ImmoSnapshot> load() async => ImmoSnapshot(
    balanceMinor: 0,
    checkingBalanceMinor: 100000000,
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
  Future<ImmoResult> deposit(int amountMinor) async => ImmoResult.done;
  @override
  Future<ImmoResult> withdraw(int amountMinor) async => ImmoResult.done;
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
