import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/investissement/immobilier/application/immobilier_controller.dart';
import 'package:solaris/features/investissement/immobilier/catalog/property_definition.dart';
import 'package:solaris/features/investissement/immobilier/contracts/immo_models.dart';
import 'package:solaris/features/investissement/immobilier/contracts/immo_repository.dart';
import 'package:solaris/features/investissement/immobilier/immobilier_module.dart';
import 'package:solaris/features/investissement/immobilier/rules/badge_rules.dart';
import 'package:solaris/features/investissement/immobilier/rules/card_rules.dart';
import 'package:solaris/features/investissement/immobilier/ui/screens/badges_screen.dart';
import 'package:solaris/features/investissement/immobilier/ui/screens/card_detail_screen.dart';
import 'package:solaris/features/investissement/immobilier/ui/screens/immo_home_screen.dart';
import 'package:solaris/features/investissement/immobilier/ui/screens/market_screen.dart';
import 'package:solaris/features/investissement/immobilier/ui/screens/owned_property_screen.dart';
import 'package:solaris/features/investissement/immobilier/ui/screens/property_detail_screen.dart';
import 'package:solaris/features/investissement/immobilier/ui/widgets/immo_card_visual.dart';
import 'package:solaris/features/investissement/investissement_shell.dart';
import 'package:solaris/features/investissement/immobilier/ui/widgets/immo_badge_slot.dart';

import 'immo_test_support.dart';

void main() {
  final catalog = loadCatalog();
  final villa = catalog.singleWhere((property) => property.id == 'p16');
  final unowned = catalog.singleWhere((property) => property.id == 'p18');

  Future<ImmobilierController> controller({_FakeRepository? repository}) async {
    final result = ImmobilierController(repository ?? _FakeRepository(catalog));
    await result.initialize(catalog);
    return result;
  }

  void usePhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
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

  testWidgets('Sans contact retourne la carte sur l’accueil', (tester) async {
    usePhone(tester);
    final repository = _FakeRepository(catalog)
      ..badges.add('first_roof')
      ..equippedByCard['base'] = {'first_roof'}
      ..equippedSlotsByCard['base'] = {'first_roof': 0};
    final immo = await controller(repository: repository);
    await tester.pumpWidget(
      MaterialApp(home: ImmoHomeScreen(controller: immo)),
    );

    expect(find.byTooltip('Sans contact'), findsOneWidget);
    await tester.tap(find.byType(ImmoCardFront));
    await tester.pumpAndSettle();
    expect(find.byType(ImmoCardBack), findsNothing);
    await tester.tap(find.byTooltip('Sans contact'));
    await tester.pumpAndSettle();
    expect(find.byType(ImmoCardBack), findsOneWidget);
    expect(find.byType(ImmoBadgeSlot), findsNWidgets(10));
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Icon && widget.icon == Icons.workspace_premium_rounded,
      ),
      findsNWidgets(2),
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('le marché présente sept groupes libres puis leur palier', (
    tester,
  ) async {
    usePhone(tester);
    final immo = await controller();
    await tester.pumpWidget(MaterialApp(home: MarketScreen(controller: immo)));

    for (final title in [
      'Palier 1 — Studios & débuts',
      'Palier 2 — Appartements & villas',
      'Palier 3 — Penthouses & prestige',
      'Palier 4 — Hôtels particuliers & villas de stars',
      'Palier 5 — Palais & châteaux',
      'Palier 6 — Îles privées & tours',
      'Palier 7 — Gratte-ciel',
    ]) {
      final groupTitle = find.text(title);
      await tester.scrollUntilVisible(
        groupTitle,
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(groupTitle, findsOneWidget);
    }
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.text('Tout'), findsNothing);
    expect(find.text('Favoris'), findsNothing);
    expect(find.text('Prix ↑'), findsNothing);
    expect(find.text('Loyer ↓'), findsNothing);

    final group = find.text('Palier 2 — Appartements & villas');
    await tester.scrollUntilVisible(
      group,
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(group);
    await tester.pumpAndSettle();
    final tierScreen = tester.widget<MarketTierScreen>(
      find.byType(MarketTierScreen),
    );
    expect(tierScreen.properties, hasLength(19));
    expect(
      tierScreen.properties.every((property) => property.tier == 2),
      isTrue,
    );
    expect(find.text('Palier 1 — Studios & débuts'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('p13')));
    await tester.pumpAndSettle();
    expect(find.byType(PropertyDetailScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('la fiche de carte équipe et retire les badges selon sa limite', (
    tester,
  ) async {
    usePhone(tester);
    final repository = _FakeRepository(catalog)..badges.add('first_roof');
    final immo = await controller(repository: repository);
    await tester.pumpWidget(
      MaterialApp(
        home: CardDetailScreen(controller: immo, card: ImmoCard.byId('base')),
      ),
    );

    expect(find.text('Badges équipés : 0 / 1'), findsOneWidget);
    await tester.tap(find.text('Équiper'));
    await tester.pumpAndSettle();
    expect(find.text('Badges équipés : 1 / 1'), findsOneWidget);
    expect(find.text('Retirer'), findsOneWidget);
    await tester.tap(find.text('Retirer'));
    await tester.pumpAndSettle();
    expect(find.text('Badges équipés : 0 / 1'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('les badges bloqués affichent condition et progression', (
    tester,
  ) async {
    usePhone(tester);
    final immo = await controller();
    await tester.pumpWidget(MaterialApp(home: BadgesScreen(controller: immo)));

    expect(
      find.text('Condition : Posséder les 18 biens du Palier 1.'),
      findsOneWidget,
    );
    expect(find.text('Biens du Palier 1 : 0 / 18'), findsOneWidget);
    expect(find.text('Avantage : +0,5 % de loyer'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline_rounded), findsWidgets);
    expect(find.byType(LinearProgressIndicator), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Badges permet de choisir un emplacement et retire le bouton si plein',
    (tester) async {
      usePhone(tester);
      final repository = _FakeRepository(catalog)
        ..badges.addAll(['first_roof', 'landlord']);
      final immo = await controller(repository: repository);
      await tester.pumpWidget(
        MaterialApp(home: BadgesScreen(controller: immo)),
      );

      await tester.tap(find.text('Équiper').first);
      await tester.pumpAndSettle();
      expect(find.text('Choisir un emplacement'), findsOneWidget);
      await tester.tap(find.text('Emplacement 1'));
      await tester.pumpAndSettle();
      expect(find.text('Retirer'), findsOneWidget);

      await tester.tap(find.text('Équiper').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('La carte Base est pleine'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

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
    expect(find.textContaining('Frais de vente (12,0 %)'), findsOneWidget);
    expect(find.textContaining('Montant réellement crédité'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
  });

  testWidgets('avertit du bénéfice plafonné avant la vente', (tester) async {
    usePhone(tester);
    final repository = _FakeRepository(catalog)
      .._immoBalanceMinor = 9999999
      .._purchasePriceMinor = 1;
    await tester.pumpWidget(
      MaterialApp(
        home: OwnedPropertyScreen(
          controller: await controller(repository: repository),
          propertyId: villa.id,
        ),
      ),
    );

    await tester.tap(find.text('Vendre'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Plafond atteint'), findsOneWidget);
    expect(find.textContaining('ne seront pas crédités'), findsOneWidget);
    expect(find.textContaining('Montant réellement crédité'), findsOneWidget);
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
    expect(find.text('Dépôt'), findsNothing);
    expect(find.text('Retrait'), findsNothing);
    expect(find.byTooltip('Services'), findsOneWidget);

    await tester.tap(find.byTooltip('Services'));
    await tester.pumpAndSettle();
    expect(find.text('Dépôt'), findsOneWidget);
    expect(find.text('Retrait'), findsOneWidget);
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

    await tester.tap(find.byTooltip('Services'));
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
  final Set<String> badges = {};
  final Map<String, Set<String>> equippedByCard = {};
  final Map<String, Map<String, int>> equippedSlotsByCard = {};
  int _immoBalanceMinor = 0;
  int _checkingBalanceMinor = 100000000;
  int? _purchasePriceMinor;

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
        property: catalog.singleWhere((property) => property.id == 'p16'),
        purchasePriceMinor:
            _purchasePriceMinor ??
            catalog.singleWhere((property) => property.id == 'p16').priceMinor,
        upgrades: const {},
        upgradeSpendMinor: 0,
      ),
    },
    favorites: const {},
    badges: {...badges},
    selectedCardId: 'base',
    cardNumbers: const {'base': '1234567890123456'},
    equippedBadgesByCard: {
      for (final entry in equippedByCard.entries) entry.key: {...entry.value},
    },
    equippedBadgeSlotsByCard: {
      for (final entry in equippedSlotsByCard.entries)
        entry.key: {...entry.value},
    },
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

  @override
  Future<ImmoResult> toggleEquippedBadge({
    required String cardId,
    required String badgeId,
    int? slotIndex,
  }) async {
    final card = ImmoCard.byId(cardId);
    if (!isCardUnlocked(card, badges)) return ImmoResult.cardLocked;
    if (!badges.contains(badgeId)) return ImmoResult.badgeLocked;
    final equipped = equippedByCard.putIfAbsent(cardId, () => <String>{});
    final slots = equippedSlotsByCard.putIfAbsent(
      cardId,
      () => <String, int>{},
    );
    if (equipped.remove(badgeId)) {
      slots.remove(badgeId);
      return ImmoResult.done;
    }
    if (equipped.length >= card.maxBadgeSlots) {
      return ImmoResult.badgeSlotsFull;
    }
    final usedSlots = slots.values.toSet();
    final targetSlot =
        slotIndex ??
        List<int>.generate(
          card.maxBadgeSlots,
          (index) => index,
        ).firstWhere((index) => !usedSlots.contains(index), orElse: () => -1);
    if (targetSlot < 0 ||
        targetSlot >= card.maxBadgeSlots ||
        usedSlots.contains(targetSlot)) {
      return ImmoResult.badgeSlotsFull;
    }
    equipped.add(badgeId);
    slots[badgeId] = targetSlot;
    return ImmoResult.done;
  }
}
