import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/business/holding/data/holding_models.dart';
import 'package:solaris/features/business/holding/data/holding_repository.dart';
import 'package:solaris/features/business/holding/rules/holding_config.dart';
import 'package:solaris/features/business/holding/rules/holding_rules.dart';
import 'package:solaris/features/business/holding/ui/holding_controller.dart';
import 'package:solaris/features/business/holding/ui/screens/holding_fusions_screen.dart';

class _HoldingStore implements HoldingStore {
  _HoldingStore({
    bool allOwned = false,
    this.createResult = HoldingActionResult.success,
  }) {
    final companies = [
      for (var index = 0; index < HoldingConfig.topCount; index++)
        HoldingCompanyShare(
          ticker: 'T${index.toString().padLeft(2, '0')}',
          totalShares: 100,
          floatShares: 100,
          currentPriceMinor: 100,
          ownedShares: allOwned ? 100 : 5,
          dividendYieldBps: 0,
        ),
    ];
    _snapshot = HoldingSnapshot(
      topCompanies: companies,
      targets: const [],
      stockCashMinor: HoldingRules.requiredStockCashMinor(companies).toInt(),
      businessCashMinor: HoldingConfig.businessCashRequiredMinor,
      holdingExists: false,
      name: null,
      currentStage: null,
      status: null,
      stageStartedAtMs: null,
      stageEndsAtMs: null,
      reserveMinor: 0,
      cashMinor: 0,
      realizedGainsMinor: 0,
      realizedLossesMinor: 0,
      feesMinor: 0,
      dividendsTotalMinor: 0,
      acquisitionCostMinor: 0,
      nowMs: 0,
    );
  }

  late HoldingSnapshot _snapshot;
  final HoldingActionResult createResult;
  String? createdName;

  @override
  Future<HoldingSnapshot> read() async => _snapshot;

  @override
  Future<HoldingActionResult> create(String name) async {
    final normalized = name.trim();
    if (normalized.isEmpty || normalized.length > 40) {
      return HoldingActionResult.invalidName;
    }
    if (createResult != HoldingActionResult.success) return createResult;
    createdName = normalized;
    return createResult;
  }

  @override
  Future<HoldingActionResult> resume() async => HoldingActionResult.unavailable;

  @override
  Future<HoldingActionResult> rename(String name) async =>
      HoldingActionResult.unavailable;

  @override
  Future<HoldingActionResult> close() async => HoldingActionResult.unavailable;
}

void main() {
  testWidgets('Société holding : Ouvrir valide puis enregistre le nom', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = _HoldingStore();
    final controller = HoldingController(repository: store);
    await controller.refresh();
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: HoldingFusionsScreen(
          controller: controller,
          onOpenHolding: () => opened = true,
          onExit: () {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Société holding'), findsNWidgets(2));
    expect(find.text('40 titres marqués · HLD'), findsOneWidget);
    expect(find.text('Compte Bourse (acc_stocks)'), findsOneWidget);
    expect(find.text('Compte Business (acc_business)'), findsOneWidget);
    expect(find.text('Ouvrir'), findsOneWidget);

    await tester.ensureVisible(find.text('Ouvrir'));
    await tester.tap(find.text('Ouvrir'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Nom de la société'), findsOneWidget);

    await tester.tap(find.text('Valider'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Le nom est obligatoire.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '  Solaris Group  ');
    await tester.tap(find.text('Valider'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(store.createdName, 'Solaris Group');
    expect(opened, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('Compte Bourse à zéro requis affiche une barre pleine', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final controller = HoldingController(
      repository: _HoldingStore(allOwned: true),
    );
    await controller.refresh();
    await tester.pumpWidget(
      MaterialApp(
        home: HoldingFusionsScreen(
          controller: controller,
          onOpenHolding: () {},
          onExit: () {},
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Toutes les parts sont déjà détenues'), findsOneWidget);
    expect(find.textContaining('/ 0 L'), findsNothing);
    final progressBars = tester
        .widgetList<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        )
        .toList();
    expect(progressBars[1].value, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('affiche clairement le refus faute d’emplacement libre', (
    tester,
  ) async {
    final controller = HoldingController(
      repository: _HoldingStore(
        createResult: HoldingActionResult.noSlotAvailable,
      ),
    );
    await controller.refresh();

    await tester.pumpWidget(
      MaterialApp(
        home: HoldingFusionsScreen(
          controller: controller,
          onOpenHolding: () {},
          onExit: () {},
        ),
      ),
    );
    await tester.ensureVisible(find.text('Ouvrir'));
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Solaris');
    await tester.tap(find.text('Valider'));
    await tester.pump();

    expect(
      find.text(
        'Aucun emplacement libre. Achetez un emplacement avant d’ouvrir la Holding.',
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}
