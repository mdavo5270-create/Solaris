import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/investissement/immobilier/rules/badge_rules.dart';
import 'package:solaris/features/investissement/immobilier/rules/card_rules.dart';
import 'package:solaris/features/investissement/immobilier/rules/immo_math.dart';
import 'package:solaris/features/investissement/immobilier/rules/market_query.dart';
import 'package:solaris/features/investissement/immobilier/rules/rent_rules.dart';
import 'package:solaris/features/investissement/immobilier/rules/upgrade_rules.dart';

import 'immo_test_support.dart';

void main() {
  final catalog = loadCatalog();

  test('le catalogue contient les 120 biens classés par prix', () {
    expect(catalog, hasLength(120));
    expect(catalog.map((p) => p.rank), List.generate(120, (i) => i + 1));
    expect(catalog.first.priceMinor, 5000000);
    expect(catalog.last.id, 'p120');
    expect(catalog.last.priceMinor, 2200000000000);
    expect(
      List.generate(
        7,
        (index) =>
            catalog.where((property) => property.tier == index + 1).length,
      ),
      [18, 19, 19, 18, 17, 15, 14],
    );
    for (var i = 1; i < catalog.length; i++) {
      expect(catalog[i].priceMinor, greaterThan(catalog[i - 1].priceMinor));
    }
    expect(
      catalog.map((property) => property.id),
      containsAll(
        List.generate(
          77,
          (index) => 'p${(index + 1).toString().padLeft(2, '0')}',
        ),
      ),
    );
  });

  test('loyers des biens p01, p16, p77 et p120', () {
    expect(monthlyRentMinor(catalog[0].priceMinor), 25000);
    final p16 = catalog.singleWhere((property) => property.id == 'p16');
    final p77 = catalog.singleWhere((property) => property.id == 'p77');
    final p120 = catalog.singleWhere((property) => property.id == 'p120');
    expect(p16.name, 'Villa moderne');
    expect(monthlyRentMinor(p16.priceMinor), 225000);
    expect(monthlyRentMinor(p77.priceMinor), 7500000000);
    expect(monthlyRentMinor(p120.priceMinor), 11000000000);
    expect(
      propertyValueMinor(p120.priceMinor, UpgradeType.values),
      3300000000000,
    );
  });

  test('bonus propre à la carte et bonus des badges équipés', () {
    final silver = ImmoCard.byId('silver');
    expect(silver.rentBonusBps, 300);
    expect(badgeRentBonusBps({'landlord'}), 100);
    expect(monthlyRentMinor(45000000, bonusBps: 300), 231750);
    expect(monthlyRentMinor(45000000, bonusBps: 400), 234000);
  });

  test('les 7 améliorations restent exactes sur 15 milliards', () {
    const price = 1500000000000;
    expect(UpgradeType.values.map((type) => type.costBps), [
      200,
      500,
      400,
      300,
      1000,
      600,
      400,
    ]);
    expect(UpgradeType.values.map((type) => type.gainBps), [
      300,
      800,
      600,
      500,
      1400,
      800,
      600,
    ]);
    expect(UpgradeType.pool.costMinor(price), 150000000000);
    expect(propertyValueMinor(price, UpgradeType.values), 2250000000000);
    expect(applyBps(9000000000000000, 5000), 4500000000000000);
    expect(
      applyBpsBigInt(BigInt.parse('9007199254740993'), 5000),
      BigInt.parse('4503599627370496'),
    );
    expect(
      propertyValueBigInt(price, UpgradeType.values),
      BigInt.from(2250000000000),
    );
  });

  test('les frais de vente rendent les améliorations non rentables', () {
    const price = 100000000;
    final improvementCost = UpgradeType.values.fold(
      0,
      (total, type) => total + type.costMinor(price),
    );
    final netWithoutUpgrades = saleProceedsMinor(price);
    final netWithUpgrades = saleProceedsMinor(
      propertyValueMinor(price, UpgradeType.values),
    );

    expect(saleFeeBps, 1200);
    expect(netWithoutUpgrades, lessThan(price));
    expect(netWithUpgrades, lessThan(price + improvementCost));
  });

  test('10 cartes, 10 badges et leurs emplacements de badges', () {
    expect(ImmoCard.cards, hasLength(10));
    expect(ImmoBadge.badges, hasLength(10));
    expect(
      ImmoCard.cards.map((card) => card.maxBadgeSlots),
      List.generate(10, (index) => index + 1),
    );
    for (var i = 1; i < ImmoCard.cards.length; i++) {
      expect(
        ImmoCard.cards[i].rentBonusBps,
        greaterThan(ImmoCard.cards[i - 1].rentBonusBps),
      );
    }
    expect(isCardUnlocked(ImmoCard.byId('base'), {}), isTrue);
    expect(isCardUnlocked(ImmoCard.byId('silver'), {}), isFalse);
    expect(isCardUnlocked(ImmoCard.byId('gold'), {}), isFalse);
    expect(isCardUnlocked(ImmoCard.byId('platinum'), {}), isFalse);
  });

  test('conditions des 10 badges, effets et plafond de loyer', () {
    expect(ImmoBadge.badges.map((badge) => badge.ownedTier), [
      null,
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      null,
      null,
    ]);
    expect(ImmoBadge.badges.map((badge) => badge.minOwned), [
      1,
      18,
      19,
      19,
      18,
      17,
      15,
      14,
      50,
      120,
    ]);
    expect(ImmoBadge.badges.map((badge) => badge.minUpgrades), [
      0,
      0,
      10,
      25,
      50,
      80,
      120,
      0,
      200,
      300,
    ]);
    expect(ImmoBadge.badges.map((badge) => badge.minPropertyValueMinor), [
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      empirePropertyValueMinor,
      0,
    ]);
    const completeState = BadgeProgressState(
      ownedByTier: {1: 18, 2: 19, 3: 19, 4: 18, 5: 17, 6: 15, 7: 14},
      totalOwned: 120,
      totalUpgrades: 300,
      propertyValueMinor: empirePropertyValueMinor,
    );
    expect(
      ImmoBadge.badges.every((badge) => badge.isEarned(completeState)),
      isTrue,
    );
    expect(ImmoBadge.badges.map((badge) => badge.rentBonusBps), [
      50,
      100,
      100,
      100,
      150,
      150,
      150,
      200,
      200,
      300,
    ]);
    expect(ImmoBadge.badges.map((badge) => badge.upgradeDiscountBps), [
      0,
      0,
      0,
      200,
      400,
      0,
      600,
      0,
      0,
      0,
    ]);
    expect(ImmoBadge.badges.map((badge) => badge.saleFeeDiscountBps), [
      0,
      0,
      0,
      0,
      0,
      500,
      0,
      800,
      1000,
      0,
    ]);
    expect(
      badgeRentBonusBps(ImmoBadge.badges.map((badge) => badge.id)),
      maxBadgeRentBonusBps,
    );
    expect(
      monthlyRentMinor(100000000, bonusBps: 2500 + maxBadgeRentBonusBps),
      700000,
    );
    expect(badgeUpgradeDiscountBps({'promoter', 'builder', 'tycoon'}), 1200);
    expect(
      badgeSaleFeeDiscountBps({'district_master', 'skyscraper', 'empire'}),
      2300,
    );
    expect(minSaleFeeBps, 400);
    expect(effectiveSaleFeeBps(feeDiscountBps: 500), 700);
    expect(effectiveSaleFeeBps(feeDiscountBps: 2300), minSaleFeeBps);
    expect(saleProceedsMinor(10000000, feeDiscountBps: 2300), 9600000);
    expect(UpgradeType.paint.costMinor(10000000, discountBps: 200), 196000);
    expect(saleProceedsMinor(10000000, feeDiscountBps: 500), 9300000);

    final shortOnTierOne = BadgeProgressState(
      ownedByTier: const {1: 17, 2: 19, 3: 19, 4: 18, 5: 17, 6: 15, 7: 14},
      totalOwned: 119,
      totalUpgrades: 300,
      propertyValueMinor: empirePropertyValueMinor,
    );
    expect(ImmoBadge.byId('landlord').isEarned(shortOnTierOne), isFalse);
    expect(
      ImmoBadge.byId('landlord').progress(shortOnTierOne).metrics.single.label,
      'Biens du Palier 1',
    );

    final shortOnEmpireValue = BadgeProgressState(
      ownedByTier: completeState.ownedByTier,
      totalOwned: 120,
      totalUpgrades: 300,
      propertyValueMinor: empirePropertyValueMinor - 1,
    );
    expect(ImmoBadge.byId('empire').isEarned(shortOnEmpireValue), isFalse);
  });

  test('loyer périodique, rattrapage plafonné et recul d’horloge', () {
    expect(accrueRent(nowMs: rentPeriodMs - 1, anchorMs: 0).periods, 0);
    final two = accrueRent(nowMs: rentPeriodMs * 2 + 5, anchorMs: 0);
    expect((two.periods, two.anchorMs), (2, rentPeriodMs * 2));
    final capped = accrueRent(nowMs: rentPeriodMs * 100, anchorMs: 0);
    expect((capped.periods, capped.anchorMs), (6, rentPeriodMs * 100));
    expect(accrueRent(nowMs: 0, anchorMs: rentPeriodMs).periods, 0);
  });

  test('7 groupes de marché libres avec les effectifs demandés', () {
    expect(immoMarketGroups, hasLength(7));
    expect(immoMarketGroups.map((group) => group.expectedCount), [
      18,
      19,
      19,
      18,
      17,
      15,
      14,
    ]);
    expect(
      immoMarketGroups.map(
        (group) => propertiesForTier(catalog, group.tier).length,
      ),
      immoMarketGroups.map((group) => group.expectedCount),
    );
    expect(immoMarketGroups.map((group) => group.title), [
      'Palier 1 — Studios & débuts',
      'Palier 2 — Appartements & villas',
      'Palier 3 — Penthouses & prestige',
      'Palier 4 — Hôtels particuliers & villas de stars',
      'Palier 5 — Palais & châteaux',
      'Palier 6 — Îles privées & tours',
      'Palier 7 — Gratte-ciel',
    ]);
  });
}
