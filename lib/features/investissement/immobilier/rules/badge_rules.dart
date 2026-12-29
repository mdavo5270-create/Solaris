import 'card_rules.dart';

const int maxBadgeRentBonusBps = 1500;
const int empirePropertyValueMinor = 2500000000000;

class BadgeProgressState {
  const BadgeProgressState({
    required this.ownedByTier,
    required this.totalOwned,
    required this.totalUpgrades,
    required this.propertyValueMinor,
  });

  final Map<int, int> ownedByTier;
  final int totalOwned;
  final int totalUpgrades;
  final int propertyValueMinor;

  int ownedInTier(int tier) => ownedByTier[tier] ?? 0;
}

class BadgeProgressMetric {
  const BadgeProgressMetric({
    required this.label,
    required this.current,
    required this.target,
    this.isCurrency = false,
  });

  final String label;
  final int current;
  final int target;
  final bool isCurrency;

  bool get isComplete => current >= target;
}

class ImmoBadgeProgress {
  const ImmoBadgeProgress(this.metrics);

  final List<BadgeProgressMetric> metrics;

  bool get isComplete => metrics.every((metric) => metric.isComplete);
}

class ImmoBadge {
  const ImmoBadge(
    this.id,
    this.name,
    this.cardId,
    this.condition, {
    this.rentBonusBps = 0,
    this.upgradeDiscountBps = 0,
    this.saleFeeDiscountBps = 0,
    this.ownedTier,
    this.minOwned = 0,
    this.minUpgrades = 0,
    this.minPropertyValueMinor = 0,
  });

  final String id;
  final String name;
  final String cardId;
  final String condition;
  final int rentBonusBps;
  final int upgradeDiscountBps;
  final int saleFeeDiscountBps;
  final int? ownedTier;
  final int minOwned;
  final int minUpgrades;
  final int minPropertyValueMinor;

  ImmoBadgeProgress progress(BadgeProgressState state) {
    final metrics = <BadgeProgressMetric>[];
    if (ownedTier case final tier?) {
      metrics.add(
        BadgeProgressMetric(
          label: 'Biens du Palier $tier',
          current: state.ownedInTier(tier),
          target: minOwned,
        ),
      );
    } else if (minOwned > 0) {
      metrics.add(
        BadgeProgressMetric(
          label: 'Biens détenus',
          current: state.totalOwned,
          target: minOwned,
        ),
      );
    }
    if (minUpgrades > 0) {
      metrics.add(
        BadgeProgressMetric(
          label: 'Améliorations',
          current: state.totalUpgrades,
          target: minUpgrades,
        ),
      );
    }
    if (minPropertyValueMinor > 0) {
      metrics.add(
        BadgeProgressMetric(
          label: 'Patrimoine immobilier',
          current: state.propertyValueMinor,
          target: minPropertyValueMinor,
          isCurrency: true,
        ),
      );
    }
    return ImmoBadgeProgress(metrics);
  }

  bool isEarned(BadgeProgressState state) => progress(state).isComplete;

  static const badges = <ImmoBadge>[
    ImmoBadge(
      'first_roof',
      'Premier toit',
      'base',
      'Posséder 1 bien, tous paliers confondus.',
      rentBonusBps: 50,
      minOwned: 1,
    ),
    ImmoBadge(
      'landlord',
      'Bailleur',
      'silver',
      'Posséder les 18 biens du Palier 1.',
      rentBonusBps: 100,
      ownedTier: 1,
      minOwned: 18,
    ),
    ImmoBadge(
      'rentier',
      'Rentier',
      'gold',
      'Posséder les 19 biens du Palier 2 et réaliser 10 améliorations.',
      rentBonusBps: 100,
      ownedTier: 2,
      minOwned: 19,
      minUpgrades: 10,
    ),
    ImmoBadge(
      'promoter',
      'Promoteur',
      'platinum',
      'Posséder les 19 biens du Palier 3 et réaliser 25 améliorations.',
      rentBonusBps: 100,
      upgradeDiscountBps: 200,
      ownedTier: 3,
      minOwned: 19,
      minUpgrades: 25,
    ),
    ImmoBadge(
      'builder',
      'Bâtisseur',
      'sapphire',
      'Posséder les 18 biens du Palier 4 et réaliser 50 améliorations.',
      rentBonusBps: 150,
      upgradeDiscountBps: 400,
      ownedTier: 4,
      minOwned: 18,
      minUpgrades: 50,
    ),
    ImmoBadge(
      'district_master',
      'Quartier maître',
      'emerald',
      'Posséder les 17 biens du Palier 5 et réaliser 80 améliorations.',
      rentBonusBps: 150,
      saleFeeDiscountBps: 500,
      ownedTier: 5,
      minOwned: 17,
      minUpgrades: 80,
    ),
    ImmoBadge(
      'tycoon',
      'Magnat',
      'ruby',
      'Posséder les 15 biens du Palier 6 et réaliser 120 améliorations.',
      rentBonusBps: 150,
      upgradeDiscountBps: 600,
      ownedTier: 6,
      minOwned: 15,
      minUpgrades: 120,
    ),
    ImmoBadge(
      'skyscraper',
      'Gratte-ciel',
      'diamond',
      'Posséder les 14 biens du Palier 7.',
      rentBonusBps: 200,
      saleFeeDiscountBps: 800,
      ownedTier: 7,
      minOwned: 14,
    ),
    ImmoBadge(
      'empire',
      'Empire',
      'black',
      'Posséder 50 biens, réaliser 200 améliorations et atteindre '
          '25 Md Lira de patrimoine immobilier.',
      rentBonusBps: 200,
      saleFeeDiscountBps: 1000,
      minOwned: 50,
      minUpgrades: 200,
      minPropertyValueMinor: empirePropertyValueMinor,
    ),
    ImmoBadge(
      'urban_legend',
      'Légende urbaine',
      'legend',
      'Posséder les 120 biens et réaliser 300 améliorations.',
      rentBonusBps: 300,
      minOwned: 120,
      minUpgrades: 300,
    ),
  ];

  static ImmoBadge byId(String id) =>
      badges.firstWhere((badge) => badge.id == id);
}

int badgeRentBonusBps(Iterable<String> badgeIds) {
  final total = _sumBadgeValue(badgeIds, (badge) => badge.rentBonusBps);
  return total > maxBadgeRentBonusBps ? maxBadgeRentBonusBps : total;
}

int badgeUpgradeDiscountBps(Iterable<String> badgeIds) =>
    _sumBadgeValue(badgeIds, (badge) => badge.upgradeDiscountBps);

int badgeSaleFeeDiscountBps(Iterable<String> badgeIds) =>
    _sumBadgeValue(badgeIds, (badge) => badge.saleFeeDiscountBps);

int _sumBadgeValue(
  Iterable<String> badgeIds,
  int Function(ImmoBadge badge) valueOf,
) {
  final ids = badgeIds.toSet();
  return ImmoBadge.badges
      .where((badge) => ids.contains(badge.id))
      .fold(0, (total, badge) => total + valueOf(badge));
}

/// Niveau immobilier : 1 + nombre de badges débloqués, plafonné à 10.
int immoLevel(Set<String> badges) {
  final level = 1 + badges.length;
  return level > 10 ? 10 : level;
}

/// Seule la carte Base est ouverte au départ ; les badges débloquent les suivantes.
bool isCardUnlocked(ImmoCard card, Set<String> badges) =>
    card.level <= immoLevel(badges);
