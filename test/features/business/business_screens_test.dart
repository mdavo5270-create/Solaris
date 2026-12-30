import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/database/daos/account_dao.dart';
import 'package:solaris/core/theme/app_theme.dart';
import 'package:solaris/core/ui/solaris_shell.dart';
import 'package:solaris/features/business/business_module.dart';
import 'package:solaris/features/business/data/business_repository.dart';
import 'package:solaris/features/business/data/models/business_models.dart';
import 'package:solaris/features/business/ui/business_controller.dart';

class _Store implements BusinessStore {
  int checking = 1000000;
  int balance = 0;
  int slots = 3;

  @override
  Future<BusinessSnapshot> read() async => BusinessSnapshot(
    checkingBalanceMinor: checking,
    balanceMinor: balance,
    accountNumber: '123456789012',
    playerName: 'Joueur',
    slotsOwned: slots,
  );

  @override
  Future<SlotPurchaseResult> buySlot() async {
    final price = (await read()).nextSlotPriceMinor.toInt();
    if (price > balance) return SlotPurchaseResult.insufficientFunds;
    balance -= price;
    slots++;
    return SlotPurchaseResult.success;
  }

  @override
  Future<bool> transfer(BusinessTransferKind kind, int amountMinor) async {
    final sign = kind == BusinessTransferKind.deposit ? 1 : -1;
    checking -= sign * amountMinor;
    balance += sign * amountMinor;
    return true;
  }
}

class _Accounts extends AccountDao {
  @override
  Future<List<Map<String, Object?>>> getAccounts() async => [
    for (final id in [
      'acc_checking',
      'acc_stocks',
      'acc_immo',
      'acc_crypto',
      'acc_business',
    ])
      {'id': id, 'balance_minor': 0, 'account_number': '1234'},
  ];
}

void main() {
  late _Store store;
  late BusinessController controller;

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    store = _Store();
    controller = BusinessController(store: store);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(body: BusinessModule(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('accueil : recto, puis verso, puis recto', (tester) async {
    await open(tester);
    expect(find.text('Compte Business'), findsOneWidget);
    expect(find.text('0,00 Lira'), findsOneWidget);
    expect(find.text('Compte ** 9012'), findsOneWidget);
    expect(find.text('Emplacements 0 / 3'), findsOneWidget);
    expect(
      find.text('Les entreprises que vous fondez apparaîtront ici.'),
      findsOneWidget,
    );

    await tap(tester, find.byTooltip('Voir le revenu'));
    expect(find.text('0,00 Lira / h'), findsOneWidget);
    expect(find.text('1234 5678 9012'), findsOneWidget);
    expect(find.byTooltip('Services'), findsNothing);

    await tap(tester, find.byTooltip('Retourner la carte'));
    expect(find.text('Compte ** 9012'), findsOneWidget);
    expect(find.text('0,00 Lira / h'), findsNothing);
  });

  testWidgets('services, emplacements, fondation et fusions', (tester) async {
    await open(tester);
    await tap(tester, find.byTooltip('Services'));
    for (final title in [
      'Emplacements commerciaux',
      'Fonder une entreprise',
      'Fusion d’entreprises',
      'Dépôt',
      'Retrait',
    ]) {
      expect(find.text(title), findsOneWidget);
    }

    await tap(tester, find.text('Emplacements commerciaux'));
    expect(find.text('Emplacements possédés : 3'), findsOneWidget);
    expect(find.text('1 000,00 Lira'), findsOneWidget);
    await tap(tester, find.text('Acheter'));
    expect(find.textContaining('il manque 1 000,00 Lira'), findsOneWidget);
    expect(store.slots, 3);
    store.balance = 100000;
    await controller.refresh();
    await tap(tester, find.text('Acheter'));
    expect(find.text('Emplacements possédés : 4'), findsOneWidget);
    expect(find.text('1 300,00 Lira'), findsOneWidget);
    await tap(tester, find.byTooltip('Retour'));

    await tap(tester, find.text('Fonder une entreprise'));
    for (final label in [
      'Restaurant',
      'Boulangerie',
      'Boutique',
      'Transport',
      'Technologie',
      'Construction',
      'Agriculture',
      'Hôtel',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    await tap(tester, find.text('Restaurant'));
    expect(find.text('Bientôt disponible'), findsOneWidget);
    await tap(tester, find.byTooltip('Retour'));

    await tap(tester, find.text('Fusion d’entreprises'));
    expect(find.text('Groupe Hôtelier'), findsOneWidget);
    expect(find.text('Chaîne Alimentaire'), findsOneWidget);
    expect(find.text('Bâtiment et Logistique'), findsOneWidget);
    final buttons = tester.widgetList<FilledButton>(find.byType(FilledButton));
    expect(find.text('Voir les conditions de création'), findsOneWidget);
    expect(buttons, hasLength(4));
    expect(buttons.where((button) => button.onPressed != null), hasLength(1));
  });

  testWidgets('Dépôt puis Retrait avec écran de réussite', (tester) async {
    await open(tester);
    await tap(tester, find.byTooltip('Services'));
    for (final (label, amount, expected) in [
      ('Dépôt', '500', 50000),
      ('Retrait', '200', 30000),
    ]) {
      await tap(tester, find.text(label));
      await tester.enterText(find.byType(TextField), amount);
      await tester.pump();
      await tap(tester, find.widgetWithText(FilledButton, label));
      expect(find.text('Opération réussie'), findsOneWidget);
      expect(store.balance, expected);
      await tap(tester, find.text('Retour à l’accueil'));
    }
  });

  testWidgets('l’onglet Business remplace le placeholder', (tester) async {
    final store = _Store();
    final controller = BusinessController(store: store);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: SolarisShell(
          hubAccountDao: _Accounts(),
          businessController: controller,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Business').last);
    await tester.pump();
    await tester.pump();
    expect(find.text('Compte Business'), findsOneWidget);

    // Le solde est relu quand l’onglet redevient actif.
    await tester.tap(find.text('Hub'));
    await tester.pump();
    store.balance = 4200;
    await tester.tap(find.text('Business').last);
    await tester.pump();
    await tester.pump();
    expect(find.text('42,00 Lira'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
