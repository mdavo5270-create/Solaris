import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/business/holding/data/holding_models.dart';
import 'package:solaris/features/business/holding/data/holding_repository.dart';
import 'package:solaris/features/business/holding/rules/holding_config.dart';
import 'package:solaris/features/business/holding/ui/holding_controller.dart';
import 'package:solaris/features/business/holding/ui/holding_module.dart';
import 'package:solaris/features/business/holding/ui/screens/holding_home_screen.dart';
import 'package:solaris/features/business/holding/ui/screens/holding_stage_screen.dart';

class _ProgressStore implements HoldingStore {
  _ProgressStore({this.startMs = 0, this.currentStage = 2});

  final int startMs;
  final int currentStage;
  int readCount = 0;

  HoldingSnapshot _snapshot(int nowMs) => HoldingSnapshot(
    topCompanies: const [],
    targets: const [],
    stockCashMinor: 0,
    businessCashMinor: 0,
    holdingExists: true,
    name: 'Test Holding',
    currentStage: currentStage,
    status: 'en_cours',
    stageStartedAtMs: 0,
    stageEndsAtMs: HoldingConfig.stageDurationMs(currentStage),
    reserveMinor: 0,
    cashMinor: 0,
    realizedGainsMinor: 0,
    realizedLossesMinor: 0,
    feesMinor: 0,
    dividendsTotalMinor: 0,
    acquisitionCostMinor: 0,
    nowMs: nowMs,
  );

  @override
  Future<HoldingSnapshot> read() async =>
      _snapshot(startMs + readCount++ * 2000);

  @override
  Future<HoldingActionResult> create(String name) async =>
      HoldingActionResult.unavailable;

  @override
  Future<HoldingActionResult> resume() async => HoldingActionResult.unavailable;

  @override
  Future<HoldingActionResult> rename(String name) async =>
      HoldingActionResult.unavailable;

  @override
  Future<HoldingActionResult> close() async => HoldingActionResult.unavailable;
}

class _CreatedHoldingRepository extends HoldingRepository {
  _CreatedHoldingRepository() : super(catalogProvider: () async => const []);

  @override
  Future<HoldingSnapshot> read() async => HoldingSnapshot(
    topCompanies: const [],
    targets: const [],
    stockCashMinor: 0,
    businessCashMinor: 0,
    holdingExists: true,
    name: 'Test Holding',
    currentStage: 0,
    status: 'en_pause',
    stageStartedAtMs: 0,
    stageEndsAtMs: HoldingConfig.stageDurationMs(0),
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

void main() {
  testWidgets('ouvre directement la Holding créée depuis Business', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HoldingModule(
          repository: _CreatedHoldingRepository(),
          openDirectlyIfCreated: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Palier 0'), findsOneWidget);
    expect(find.text('Créer une Holding'), findsNothing);
  });

  testWidgets('paliers futurs verrouillés et progression active visible', (
    tester,
  ) async {
    final controller = HoldingController(
      repository: _ProgressStore(
        startMs: HoldingConfig.stageDurationMs(2) ~/ 2,
      ),
    );
    await controller.refresh();
    var openedStage = -1;

    await tester.pumpWidget(
      MaterialApp(
        home: HoldingStageScreen(
          controller: controller,
          previewStage: 5,
          onOpenStage: (stage) => openedStage = stage,
          onOpenInfos: () {},
        ),
      ),
    );

    expect(find.textContaining('Progression · 50 %'), findsOneWidget);
    expect(find.textContaining('restantes sur 120 min'), findsOneWidget);
    expect(find.text('Aperçu du palier 5'), findsNothing);
    expect(find.text('Palier 2'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Palier 2 : Négociation'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Palier 0 : Acquisition et scellement'), findsOneWidget);
    expect(find.text('Palier 1 : Étude du marché'), findsOneWidget);
    expect(find.text('Palier 2 : Négociation'), findsOneWidget);
    expect(find.textContaining('Palier 3'), findsNothing);
    expect(find.textContaining('Palier 4'), findsNothing);
    expect(find.textContaining('Palier 5'), findsNothing);
    expect(find.text('Voir le palier suivant'), findsNothing);
    expect(openedStage, -1);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('le timer actualise le snapshot d’un palier en cours', (
    tester,
  ) async {
    final store = _ProgressStore();
    final controller = HoldingController(repository: store);
    await controller.refresh();
    expect(store.readCount, 1);
    expect(controller.snapshot!.nowMs, 0);

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();

    expect(store.readCount, 2);
    expect(controller.snapshot!.nowMs, 2000);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('au palier 0 seul le palier atteint est affiché', (tester) async {
    final controller = HoldingController(
      repository: _ProgressStore(currentStage: 0),
    );
    await controller.refresh();

    await tester.pumpWidget(
      MaterialApp(
        home: HoldingHomeScreen(
          controller: controller,
          onOpenStage: (_) {},
          onOpenInfos: () {},
        ),
      ),
    );

    expect(find.text('Palier 0 : Acquisition et scellement'), findsOneWidget);
    for (var index = 1; index <= 5; index++) {
      expect(find.textContaining('Palier $index'), findsNothing);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('au palier 2 seuls les paliers 0 à 2 sont affichés', (
    tester,
  ) async {
    final controller = HoldingController(
      repository: _ProgressStore(
        startMs: HoldingConfig.stageDurationMs(2) ~/ 2,
      ),
    );
    await controller.refresh();

    await tester.pumpWidget(
      MaterialApp(
        home: HoldingHomeScreen(
          controller: controller,
          onOpenStage: (_) {},
          onOpenInfos: () {},
        ),
      ),
    );

    expect(find.textContaining('Progression · 50 %'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Palier 2 : Négociation'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pump();
    for (var index = 0; index <= 2; index++) {
      expect(find.textContaining('Palier $index'), findsWidgets);
    }
    for (var index = 3; index <= 5; index++) {
      expect(find.textContaining('Palier $index'), findsNothing);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}
