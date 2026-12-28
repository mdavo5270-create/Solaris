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

  @override
  Future<ConstructionSnapshot> read({required int nowMs}) async =>
      ConstructionSnapshot(
        nowMs: nowMs,
        balanceMinor: balanceMinor,
        inventory: const {},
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
  }) async => ConstructionOperationResult.success;

  @override
  Future<ConstructionOperationResult> startJob({
    required String buildingId,
    required int nowMs,
  }) async => ConstructionOperationResult.success;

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
    await tester.pumpAndSettle();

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
}
