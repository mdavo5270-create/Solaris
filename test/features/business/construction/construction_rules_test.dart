import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/business/construction/data/construction_catalog_loader.dart';
import 'package:solaris/features/business/construction/data/models/construction_models.dart';
import 'package:solaris/features/business/construction/rules/construction_rules.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ConstructionCatalog catalog;

  setUpAll(() async {
    catalog = await const ConstructionCatalogLoader().load();
  });

  test('catalogue cohérent et profits horaires strictement croissants', () {
    expect(catalog.buildings, hasLength(9));
    expect(() => ConstructionRules.validateCatalog(catalog), returnsNormally);
    for (var index = 1; index < catalog.buildings.length; index++) {
      final previous = catalog.buildings[index - 1];
      final current = catalog.buildings[index];
      expect(
        current.profitLira * previous.durationHours,
        greaterThan(previous.profitLira * current.durationHours),
      );
    }
  });

  test('déblocages exigent livraisons et capitalisation', () {
    final school = catalog.building('school');
    expect(
      ConstructionRules.isUnlocked(
        building: school,
        deliveredJobs: 2,
        capitalizationMinor: 100000000,
      ),
      isFalse,
    );
    expect(
      ConstructionRules.isUnlocked(
        building: school,
        deliveredJobs: 3,
        capitalizationMinor: 0,
      ),
      isTrue,
    );
    final offices = catalog.building('office_building');
    expect(
      ConstructionRules.isUnlocked(
        building: offices,
        deliveredJobs: 5,
        capitalizationMinor: 19999999,
      ),
      isFalse,
    );
    expect(
      ConstructionRules.isUnlocked(
        building: offices,
        deliveredJobs: 5,
        capitalizationMinor: 20000000,
      ),
      isTrue,
    );
  });

  test('coût unitaire, max achetable et horloge sont exacts', () {
    expect(
      ConstructionRules.resourceCostMinor(
        resource: ConstructionResource.builders,
        quantity: 4,
        catalog: catalog,
      ),
      2000000,
    );
    expect(
      ConstructionRules.maxAffordableUnits(
        balanceMinor: 999999,
        resource: ConstructionResource.builders,
        catalog: catalog,
      ),
      1,
    );
    expect(
      ConstructionRules.endAtMs(
        building: catalog.building('private_house'),
        startedAtMs: 1000,
      ),
      10801000,
    );
    expect(
      ConstructionRules.remainingMs(
        startedAtMs: 1000,
        endsAtMs: 10801000,
        nowMs: 2000,
      ),
      10799000,
    );
    expect(
      () => ConstructionRules.remainingMs(
        startedAtMs: 1000,
        endsAtMs: 10801000,
        nowMs: 999,
      ),
      throwsStateError,
    );
  });

  test('clôture rembourse exactement 30 % en centimes', () {
    expect(
      ConstructionRules.closureRefundMinor(
        capitalizationMinor: 4500000,
        refundBps: 3000,
      ),
      1350000,
    );
  });
}
