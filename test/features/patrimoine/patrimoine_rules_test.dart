import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/patrimoine/data/models/patrimoine_models.dart';
import 'package:solaris/features/patrimoine/data/patrimoine_catalog_loader.dart';
import 'package:solaris/features/patrimoine/rules/patrimoine_rules.dart';

void main() {
  const vehicle = PatrimoineKind.vehicle;
  const collection = PatrimoineKind.collection;

  test('décote exacte arrondie au centime inférieur', () {
    expect(PatrimoineRules.resaleValueCents(1200000, vehicle), 900000);
    expect(PatrimoineRules.resaleValueCents(1200000, collection), 1020000);
    expect(PatrimoineRules.resaleValueCents(101, vehicle), 75);
    expect(PatrimoineRules.resaleValueCents(101, collection), 85);
    expect(
      PatrimoineRules.resaleValueBigInt(9007199254740993, vehicle),
      BigInt.parse('6755399441055744'),
    );
  });

  test('aucune revente ne rapporte, sans débordement', () {
    for (final price in [1, 2, 99, 101, 60000000000, 9000000000000000]) {
      for (final kind in PatrimoineKind.values) {
        final value = PatrimoineRules.resaleValueCents(price, kind);
        expect(value, lessThan(price));
        expect(value, greaterThanOrEqualTo(0));
      }
    }
  });

  test('solde insuffisant et unicité', () {
    PurchaseResult check(int balance, PatrimoineKind kind, bool owned) =>
        PatrimoineRules.checkPurchase(
          balanceCents: balance,
          priceCents: 100,
          kind: kind,
          alreadyOwned: owned,
        );
    expect(check(99, vehicle, false), PurchaseResult.insufficientFunds);
    expect(check(100, vehicle, true), PurchaseResult.success);
    expect(check(100, collection, true), PurchaseResult.alreadyOwned);
  });

  test('les 10 catalogues contiennent 253 entrées valides', () {
    const counts = [70, 20, 18, 35, 18, 18, 20, 18, 18, 18];
    // Sommes en Lira : détectent une faute de frappe sur un prix.
    const totals = [
      64340000,
      738870000,
      2187250000,
      1016700,
      168100000,
      759400000,
      528200000,
      130450000,
      262200000,
      39980000,
    ];
    final ids = <String>{};
    final names = <String>{};
    for (final category in PatrimoineCategory.values) {
      final items = PatrimoineCatalogLoader.parse(
        File(PatrimoineCatalogLoader.assetPath(category)).readAsStringSync(),
      );
      expect(items, hasLength(counts[category.index]));
      expect(
        items.fold<int>(0, (sum, item) => sum + item.priceCents),
        totals[category.index] * 100,
      );
      for (final item in items) {
        expect(item.category, category);
        expect(item.priceCents, greaterThan(0));
        expect(item.imageAsset, isNull);
        expect(ids.add(item.id), isTrue, reason: item.id);
        expect(names.add(item.name), isTrue, reason: item.name);
      }
    }
    expect(ids, hasLength(253));
  });
}
