import '../catalog/property_definition.dart';
import '../rules/badge_rules.dart';
import '../rules/card_rules.dart';
import '../rules/immo_math.dart';
import '../rules/upgrade_rules.dart';

enum ImmoResult {
  done('Opération effectuée.'),
  insufficientFunds('Solde du compte immobilier insuffisant.'),
  insufficientCheckingFunds('Solde du compte courant insuffisant.'),
  invalidAmount('Montant invalide (minimum 1,00 Lira).'),
  alreadyOwned('Vous possédez déjà ce bien.'),
  notOwned('Vous ne possédez pas ce bien.'),
  alreadyDone('Cette amélioration est déjà réalisée.'),
  cardLocked('Cette carte n’est pas débloquée.'),
  badgeLocked('Ce badge n’est pas débloqué.'),
  badgeSlotsFull('Tous les emplacements de badges sont occupés.'),
  clockRollback(
    'Horloge incohérente : rétablissez l’heure avant toute opération.',
  ),
  unknownProperty('Bien introuvable.');

  const ImmoResult(this.message);

  final String message;
}

class OwnedProperty {
  const OwnedProperty({
    required this.property,
    required this.purchasePriceMinor,
    required this.upgrades,
    required this.upgradeSpendMinor,
  });

  final PropertyDefinition property;
  final int purchasePriceMinor;
  final Set<UpgradeType> upgrades;
  final int upgradeSpendMinor;

  int get valueMinor => propertyValueMinor(property.priceMinor, upgrades);

  /// Gain net : valeur actuelle moins tout ce qui a été investi.
  int get capitalGainMinor =>
      (BigInt.from(valueMinor) -
              BigInt.from(purchasePriceMinor) -
              BigInt.from(upgradeSpendMinor))
          .toInt();
}

class ImmoSnapshot {
  const ImmoSnapshot({
    required this.balanceMinor,
    required this.checkingBalanceMinor,
    required this.playerName,
    required this.accountName,
    required this.accountNumber,
    required this.catalog,
    required this.owned,
    required this.favorites,
    required this.badges,
    required this.selectedCardId,
    required this.cardNumbers,
    this.totalUpgradeCount = 0,
    this.equippedBadgesByCard = const {},
    this.equippedBadgeSlotsByCard = const {},
    this.retainedUpgrades = const {},
    this.rentCapLostMinor = 0,
    this.clockRollback = false,
  });

  final int balanceMinor;
  final int checkingBalanceMinor;
  final String playerName;
  final String accountName;
  final String accountNumber;
  final List<PropertyDefinition> catalog;
  final Map<String, OwnedProperty> owned;
  final Set<String> favorites;
  final Set<String> badges;
  final String selectedCardId;
  final Map<String, String> cardNumbers;
  final int totalUpgradeCount;
  final Map<String, Set<String>> equippedBadgesByCard;
  final Map<String, Map<String, int>> equippedBadgeSlotsByCard;
  final Map<String, Set<UpgradeType>> retainedUpgrades;
  final int rentCapLostMinor;
  final bool clockRollback;

  ImmoCard get selectedCard => ImmoCard.byId(selectedCardId);
  int get level => immoLevel(badges);
  Set<String> equippedBadgesFor(String cardId) =>
      equippedBadgesByCard[cardId] ?? const {};
  Map<String, int> equippedBadgeSlotsFor(String cardId) =>
      equippedBadgeSlotsByCard[cardId] ?? const {};
  int? get earningsCapMinor => selectedCard.earningsCapMinor;
  int marketPriceMinor(PropertyDefinition property) => propertyValueMinor(
    property.priceMinor,
    retainedUpgrades[property.id] ?? const {},
  );
  int get rentBonusBps =>
      selectedCard.rentBonusBps +
      badgeRentBonusBps(equippedBadgesFor(selectedCardId));
  int get upgradeDiscountBps =>
      badgeUpgradeDiscountBps(equippedBadgesFor(selectedCardId));
  int get saleFeeDiscountBps =>
      badgeSaleFeeDiscountBps(equippedBadgesFor(selectedCardId));

  BadgeProgressState get badgeProgressState {
    final tierCounts = <int, int>{};
    for (final item in owned.values) {
      tierCounts.update(
        item.property.tier,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    return BadgeProgressState(
      ownedByTier: tierCounts,
      totalOwned: owned.length,
      totalUpgrades: totalUpgradeCount,
      propertyValueMinor: totalValueMinor.toInt(),
    );
  }

  String get maskedAccount =>
      '** ${accountNumber.substring(accountNumber.length - 4)}';

  String maskedCardNumber(String cardId) {
    final number = cardNumbers[cardId]!;
    return '**** **** **** ${number.substring(number.length - 4)}';
  }

  int rentOf(OwnedProperty item) =>
      monthlyRentMinor(item.valueMinor, bonusBps: rentBonusBps);

  BigInt get totalValueMinor => owned.values.fold(
    BigInt.zero,
    (sum, item) => sum + BigInt.from(item.valueMinor),
  );
}
