import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/business/holding/data/holding_models.dart';
import 'package:solaris/features/business/holding/data/holding_repository.dart';
import 'package:solaris/features/business/holding/rules/holding_config.dart';
import 'package:solaris/features/business/holding/ui/holding_controller.dart';
import 'package:solaris/features/business/holding/ui/screens/holding_home_screen.dart';
import 'package:solaris/features/business/holding/ui/screens/holding_stage_screen.dart';

class _ProgressStore implements HoldingStore {
  _ProgressStore({this.startMs = 0});

  final int startMs;
  int readCount = 0;

  HoldingSnapshot _snapshot(int nowMs) => HoldingSnapshot(
    topCompanies: const [],
    targets: const [],
    stockCashMinor: 0,
    businessCashMinor: 0,
    holdingExists: true,
    name: 'Test Holding',
    currentStage: 2,
    status: 'en_cours',
    stageStartedAtMs: 0,
    stageEndsAtMs: HoldingConfig.stageDurationMs(2),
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

void main() {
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
          previewStage: 2,
          onOpenStage: (stage) => openedStage = stage,
          onOpenInfos: () {},
        ),
      ),
    );

    expect(find.textContaining('Progression · 50 %'), findsOneWidget);
    expect(find.textContaining('restantes sur 120 min'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Palier 3 : Acquisition des participations négociées'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pump();
    final futureStage = tester.widget<ListTile>(
      find.ancestor(
        of: find.text('Palier 3 : Acquisition des participations négociées'),
        matching: find.byType(ListTile),
      ),
    );
    expect(futureStage.onTap, isNull);
    await tester.scrollUntilVisible(
      find.text('Palier 2 : Négociation'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pump();
    final activeStage = tester.widget<ListTile>(
      find.ancestor(
        of: find.text('Palier 2 : Négociation'),
        matching: find.byType(ListTile),
      ),
    );
    expect(activeStage.onTap, isNotNull);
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

  testWidgets('l’accueil ne permet pas de sauter au palier futur', (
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
    expect(find.text('Voir le palier suivant'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Palier 5 : Gestion du portefeuille et du rendement'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pump();
    expect(find.byIcon(Icons.lock_rounded), findsNWidgets(3));
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}
