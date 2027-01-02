import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/business/data/business_repository.dart';
import 'package:solaris/features/business/data/models/business_models.dart';
import 'package:solaris/features/business/rules/business_config.dart';
import 'package:solaris/features/business/ui/business_controller.dart';
import 'package:solaris/features/business/ui/screens/business_found_screen.dart';
import 'package:solaris/features/business/ui/screens/business_home_screen.dart';
import 'package:solaris/features/business/holding/data/holding_models.dart';
import 'package:solaris/features/business/holding/data/holding_repository.dart';
import 'package:solaris/features/business/holding/ui/holding_controller.dart';
import 'package:solaris/features/business/holding/ui/screens/holding_home_screen.dart';
import 'package:solaris/features/business/holding/rules/holding_config.dart';

class _BusinessStore implements BusinessStore {
  @override
  Future<BusinessSnapshot> read() async => const BusinessSnapshot(
    checkingBalanceMinor: 5_000_000,
    balanceMinor: 0,
    accountNumber: '123456789012',
    playerName: 'Joueur',
    slotsOwned: 3,
    companies: [
      BusinessCompany(
        category: BusinessCategory.holding,
        name: 'Solaris Group',
      ),
    ],
  );

  @override
  Future<SlotPurchaseResult> buySlot() async => SlotPurchaseResult.success;

  @override
  Future<bool> transfer(BusinessTransferKind kind, int amountMinor) async =>
      true;
}

class _HoldingStore implements HoldingStore {
  @override
  Future<HoldingSnapshot> read() async => HoldingSnapshot(
    topCompanies: const [],
    targets: const [],
    stockCashMinor: 0,
    businessCashMinor: 0,
    holdingExists: true,
    name: 'Solaris Group',
    currentStage: 0,
    status: 'en_cours',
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
  testWidgets('Mes entreprises affiche et ouvre la Holding par son nom', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = BusinessController(store: _BusinessStore());
    final holdingController = HoldingController(repository: _HoldingStore());
    await controller.refresh();
    await holdingController.refresh();
    var opened = false;
    final navigatorKey = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        home: BusinessHomeScreen(
          controller: controller,
          onOpenConstruction: () {},
          onOpenBank: () {},
          onOpenHolding: () {
            opened = true;
            navigatorKey.currentState!.push(
              MaterialPageRoute<void>(
                builder: (_) => HoldingHomeScreen(
                  controller: holdingController,
                  onOpenStage: (_) {},
                  onOpenInfos: () {},
                ),
              ),
            );
          },
          onOpenFounder: () {},
        ),
      ),
    );

    expect(find.text('Emplacements 1 / 3'), findsOneWidget);
    expect(find.text('Solaris Group'), findsOneWidget);
    expect(find.text('Ouvrir la Holding'), findsOneWidget);
    final icon = tester.widget<Icon>(
      find.byIcon(Icons.account_balance_rounded),
    );
    expect(icon.color, const Color(0xFF7B3F8C));

    await tester.ensureVisible(find.text('Solaris Group'));
    await tester.tap(find.text('Solaris Group'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(opened, isTrue);
    expect(find.text('Palier 0'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    holdingController.dispose();
    controller.dispose();
  });

  testWidgets('la Holding ne figure pas parmi les entreprises à fonder', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BusinessFoundScreen(onOpenConstruction: () {}, onOpenBank: () {}),
      ),
    );

    expect(find.text('Société holding'), findsNothing);
  });
}
