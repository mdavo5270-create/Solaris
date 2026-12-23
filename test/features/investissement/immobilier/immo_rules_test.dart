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

  test('le catalogue contient les 77 biens classés par prix', () {
    expect(catalog, hasLength(77));
    expect(catalog.map((p) => p.rank), List.generate(77, (i) => i + 1));
    expect(catalog.first.priceMinor, 5000000);
    expect(catalog.last.priceMinor, 1500000000000);
    for (var i = 1; i < catalog.length; i++) {
      expect(catalog[i].priceMinor, greaterThan(catalog[i - 1].priceMinor));
    }
  });

  test('loyers des biens #1, #16 et #77', () {
    expect(monthlyRentMinor(catalog[0].priceMinor), 25000);
    expect(catalog[15].name, 'Villa moderne');
    expect(monthlyRentMinor(catalog[15].priceMinor), 225000);
    expect(monthlyRentMinor(catalog[76].priceMinor), 7500000000);
  });

  test('Silver +3 %, puis +4,5 % avec le badge Bailleur', () {
    final silver = ImmoCard.byId('silver');
    expect(silver.effectiveBonusBps({}), 300);
    expect(silver.effectiveBonusBps({'landlord'}), 450);
    expect(monthlyRentMinor(45000000, bonusBps: 300), 231750);
    expect(monthlyRentMinor(45000000, bonusBps: 450), 235125);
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

  test('10 cartes, 10 badges, progression croissante', () {
    expect(ImmoCard.cards, hasLength(10));
    expect(ImmoBadge.badges, hasLength(10));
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

  test('loyer périodique, rattrapage plafonné et recul d’horloge', () {
    expect(accrueRent(nowMs: rentPeriodMs - 1, anchorMs: 0).periods, 0);
    final two = accrueRent(nowMs: rentPeriodMs * 2 + 5, anchorMs: 0);
    expect((two.periods, two.anchorMs), (2, rentPeriodMs * 2));
    final capped = accrueRent(nowMs: rentPeriodMs * 100, anchorMs: 0);
    expect((capped.periods, capped.anchorMs), (6, rentPeriodMs * 100));
    expect(accrueRent(nowMs: 0, anchorMs: rentPeriodMs).periods, 0);
  });

  test('filtres et tris du marché', () {
    expect(queryMarket(catalog, favorites: {}, tier: 7), hasLength(7));
    expect(
      queryMarket(catalog, favorites: {'p16'}, favoritesOnly: true).single.id,
      'p16',
    );
    for (final sort in [MarketSort.priceDesc, MarketSort.rentDesc]) {
      expect(queryMarket(catalog, favorites: {}, sort: sort).first.id, 'p77');
    }
  });
}
