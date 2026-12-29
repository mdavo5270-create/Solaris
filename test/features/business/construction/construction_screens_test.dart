import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/business/construction/data/construction_repository.dart';
import 'package:solaris/features/business/construction/data/models/construction_models.dart';
import 'package:solaris/features/business/construction/ui/construction_module.dart';

class _Store implements ConstructionStore {
  bool hasCompany = false;
  String name = '';
  int balanceMinor = 100000000;
  int startedAtMs = 0;
  final Map<ConstructionResource, int> inventory = {};
  final List<String> startedBuildingIds = [];
  int resourcePurchaseCount = 0;

  @override
  Future<ConstructionSnapshot> read({required int nowMs}) async =>
      ConstructionSnapshot(
        nowMs: nowMs,
        balanceMinor: balanceMinor,
        inventory: Map.of(inventory),
        jobs: const [],
        deliveredJobs: 0,
        totalGainsMinor: 0,
        averageProfitPerHourMinor: 0,
        company: hasCompany
            ? ConstructionCompany(
                name: name,
                startedAtMs: startedAtMs,
                capitalizationMinor: 4500000,
              )
            : null,
      );

  @override
  Future<ConstructionOperationResult> foundCompany({
    required String name,
    required int nowMs,
  }) async {
    hasCompany = true;
    this.name = name.trim().isEmpty ? 'Construction de Joueur' : name.trim();
    startedAtMs = nowMs;
    balanceMinor -= 4500000;
    return ConstructionOperationResult.success;
  }

  @override
  Future<ConstructionOperationResult> renameCompany({
    required String name,
    required int nowMs,
  }) async => ConstructionOperationResult.success;

  @override
  Future<ConstructionOperationResult> buyResources({
    required Map<ConstructionResource, int> quantities,
    required int nowMs,
  }) async {
    final pricesMinor = {
      ConstructionResource.builders: 500000,
      ConstructionResource.metal: 150000,
      ConstructionResource.wood: 35000,
      ConstructionResource.concrete: 23500,
    };
    final cost = quantities.entries.fold<int>(
      0,
      (sum, entry) => sum + pricesMinor[entry.key]! * entry.value,
    );
    if (cost > balanceMinor) {
      return ConstructionOperationResult.insufficientFunds;
    }
    balanceMinor -= cost;
    for (final entry in quantities.entries) {
      inventory.update(
        entry.key,
        (quantity) => quantity + entry.value,
        ifAbsent: () => entry.value,
      );
    }
    resourcePurchaseCount++;
    return ConstructionOperationResult.success;
  }

  @override
  Future<ConstructionOperationResult> startJob({
    required String buildingId,
    required int nowMs,
  }) async {
    const requirements = {
      ConstructionResource.builders: 4,
      ConstructionResource.metal: 4,
      ConstructionResource.wood: 50,
      ConstructionResource.concrete: 170,
    };
    if (requirements.entries.any(
      (entry) => (inventory[entry.key] ?? 0) < entry.value,
    )) {
      return ConstructionOperationResult.insufficientResources;
    }
    const siteFeeMinor = 18655000;
    if (balanceMinor < siteFeeMinor) {
      return ConstructionOperationResult.insufficientFunds;
    }
    balanceMinor -= siteFeeMinor;
    for (final entry in requirements.entries) {
      inventory[entry.key] = inventory[entry.key]! - entry.value;
    }
    startedBuildingIds.add(buildingId);
    return ConstructionOperationResult.success;
  }

  @override
  Future<ConstructionOperationResult> sellJob({
    required int jobId,
    required int nowMs,
  }) async => ConstructionOperationResult.success;

  @override
  Future<int?> closeCompany({required int nowMs}) async => 0;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('fondation, dashboard, ressources, catalogue et finances', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = _Store();
    await tester.pumpWidget(
      MaterialApp(home: ConstructionModule(store: store)),
    );
    await _settleConstructionLoad(tester);

    expect(find.text('Fonde ta société'), findsOneWidget);
    expect(find.text('45 000,00 ₤'), findsOneWidget);
    await tester.tap(find.text('Fonder une entreprise'));
    await tester.pumpAndSettle();
    expect(find.text('Construction de Joueur'), findsOneWidget);
    expect(find.text('Ressources'), findsOneWidget);

    final resourcesButton = find.text('Réapprovisionner les ressources');
    await tester.tap(resourcesButton);
    await tester.pumpAndSettle();
    expect(find.text('Solde Compte Business'), findsOneWidget);
    expect(find.text('Max achetable'), findsAtLeastNWidgets(1));

    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    final catalogButton = find.text('Démarrer une nouvelle construction');
    await tester.tap(catalogButton);
    await tester.pumpAndSettle();
    expect(find.text('Maison privée'), findsOneWidget);
    expect(find.text('École'), findsOneWidget);
    expect(find.text('Débloqué'), findsOneWidget);
    expect(find.text('Verrouillé'), findsAtLeastNWidgets(1));
    expect(
      find.textContaining('3 chantiers livrés et capitalisation'),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    final financeButton = find.byTooltip('Finances et fiscalité');
    await tester.tap(financeButton);
    await tester.pumpAndSettle();
    expect(find.text('Capitalisation'), findsOneWidget);
    expect(
      find.text(
        'La fiscalité sera calculée par le futur système central Impôts & Taxes. Aucun impôt n’est calculé dans ce module.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Accéder aux impôts · Bientôt disponible'),
      findsOneWidget,
    );
  });

  testWidgets('le retour de fondation revient au parent sans créer', (
    tester,
  ) async {
    final store = _Store();
    await _pumpConstructionFromBusinessHome(tester, store);

    expect(find.text('Fonde ta société'), findsOneWidget);
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();

    expect(find.text('Accueil Business'), findsOneWidget);
    expect(store.hasCompany, isFalse);
  });

  testWidgets('le retour système de fondation revient au parent', (
    tester,
  ) async {
    final store = _Store();
    await _pumpConstructionFromBusinessHome(tester, store);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Accueil Business'), findsOneWidget);
    expect(store.hasCompany, isFalse);
  });

  testWidgets(
    'catalogue : recharge inline, récapitulatif, lancement et projets',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = _Store();
      await tester.pumpWidget(
        MaterialApp(
          home: ConstructionModule(store: store, catalog: _testCatalog),
        ),
      );
      await _settleConstructionLoad(tester);
      await tester.tap(find.text('Fonder une entreprise'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Démarrer une nouvelle construction'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Maison privée'));
      await tester.pumpAndSettle();
      expect(find.text('Pas assez de ressources'), findsOneWidget);
      await tester.tap(find.text('Recharger les ressources'));
      await tester.pumpAndSettle();

      expect(find.text('4 ouvriers'), findsOneWidget);
      expect(find.text('4 t de métal'), findsOneWidget);
      expect(find.text('50 m³ de bois'), findsOneWidget);
      expect(find.text('170 m³ de béton'), findsOneWidget);
      expect(find.text('Finitions et équipements'), findsOneWidget);
      expect(find.text('Sommaire (frais de chantier inclus)'), findsOneWidget);
      await tester.tap(find.text('Remplir et construire'));
      await tester.pumpAndSettle();

      expect(find.text('Chantier lancé.'), findsOneWidget);
      expect(store.resourcePurchaseCount, 1);
      expect(store.startedBuildingIds, ['private_house']);
      await tester.tap(find.text('Voir en construction'));
      await tester.pumpAndSettle();
      expect(find.text('Liste des projets'), findsOneWidget);
    },
  );

  testWidgets('catalogue : solde insuffisant affiché dans le récapitulatif', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = _Store()..balanceMinor = 4600000;
    await tester.pumpWidget(
      MaterialApp(
        home: ConstructionModule(store: store, catalog: _testCatalog),
      ),
    );
    await _settleConstructionLoad(tester);
    await tester.tap(find.text('Fonder une entreprise'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Démarrer une nouvelle construction'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Maison privée'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recharger les ressources'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remplir et construire'));
    await tester.pumpAndSettle();

    expect(find.text('Solde insuffisant'), findsOneWidget);
    expect(store.resourcePurchaseCount, 0);
    expect(store.startedBuildingIds, isEmpty);
  });

  testWidgets('catalogue : stock complet sélectionné et lancement direct', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = _Store()
      ..inventory.addAll({
        ConstructionResource.builders: 4,
        ConstructionResource.metal: 4,
        ConstructionResource.wood: 50,
        ConstructionResource.concrete: 170,
      });
    await tester.pumpWidget(
      MaterialApp(
        home: ConstructionModule(store: store, catalog: _testCatalog),
      ),
    );
    await _settleConstructionLoad(tester);
    await tester.tap(find.text('Fonder une entreprise'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Démarrer une nouvelle construction'));
    await tester.pumpAndSettle();

    final card = find.byKey(
      const ValueKey('construction-building-private_house'),
    );
    await tester.tap(
      find.descendant(of: card, matching: find.text('Maison privée')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pas assez de ressources'), findsNothing);
    expect(find.text('Confirmer la construction'), findsOneWidget);
    final decoration =
        tester.widget<AnimatedContainer>(card).decoration! as BoxDecoration;
    expect(decoration.border!.top.color, const Color(0xFFFFC533));

    await tester.tap(find.text('Confirmer la construction'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remplir et construire'));
    await tester.pumpAndSettle();
    expect(find.text('Chantier lancé.'), findsOneWidget);
    expect(store.resourcePurchaseCount, 0);
    expect(store.startedBuildingIds, ['private_house']);
  });
}

Future<void> _pumpConstructionFromBusinessHome(
  WidgetTester tester,
  _Store store,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (homeContext) => Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: () => Navigator.of(homeContext).push(
                MaterialPageRoute<void>(
                  builder: (_) => ConstructionModule(
                    store: store,
                    catalog: _testCatalog,
                    onExit: () => Navigator.of(homeContext).pop(),
                  ),
                ),
              ),
              child: const Text('Accueil Business'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Accueil Business'));
  await _settleConstructionLoad(tester);
}

Future<void> _settleConstructionLoad(WidgetTester tester) async {
  await tester.pump();
  await tester.pumpAndSettle();
}

const _testCatalog = ConstructionCatalog(
  unitPricesLira: {
    ConstructionResource.builders: 5000,
    ConstructionResource.metal: 1500,
    ConstructionResource.wood: 350,
    ConstructionResource.concrete: 235,
  },
  creationCostLira: 45000,
  renameCostLira: 250,
  closureRefundBps: 3000,
  buildings: [
    ConstructionBuilding(
      id: 'private_house',
      name: 'Maison privée',
      durationHours: 3,
      woodM3: 50,
      concreteM3: 170,
      metalTons: 4,
      builders: 4,
      siteFeesLira: 186550,
      totalCostLira: 270000,
      salePriceLira: 324000,
      profitLira: 54000,
      unlockDelivered: 0,
      unlockCapitalizationLira: 0,
    ),
  ],
);
