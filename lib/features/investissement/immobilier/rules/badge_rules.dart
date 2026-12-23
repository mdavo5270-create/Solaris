import 'card_rules.dart';

class ImmoBadge {
  const ImmoBadge(
    this.id,
    this.name,
    this.cardId,
    this.condition, {
    this.minOwned = 0,
    this.minUpgrades = 0,
  });

  final String id;
  final String name;
  final String cardId;
  final String condition;
  final int minOwned;
  final int minUpgrades;

  /// [owned] : biens détenus ; [upgrades] : améliorations faites au total.
  bool isEarned({required int owned, required int upgrades}) =>
      owned >= minOwned && upgrades >= minUpgrades;

  static const badges = <ImmoBadge>[
    ImmoBadge(
      'first_roof',
      'Premier toit',
      'base',
      'Acheter 1 maison',
      minOwned: 1,
    ),
    ImmoBadge(
      'landlord',
      'Bailleur',
      'silver',
      'Posséder 2 maisons',
      minOwned: 2,
    ),
    ImmoBadge(
      'rentier',
      'Rentier',
      'gold',
      '1 maison et 2 améliorations',
      minOwned: 1,
      minUpgrades: 2,
    ),
    ImmoBadge(
      'promoter',
      'Promoteur',
      'platinum',
      'Faire 3 améliorations',
      minUpgrades: 3,
    ),
    ImmoBadge(
      'builder',
      'Bâtisseur',
      'sapphire',
      'Faire 7 améliorations',
      minUpgrades: 7,
    ),
    ImmoBadge(
      'district_master',
      'Quartier maître',
      'emerald',
      'Posséder 3 maisons',
      minOwned: 3,
    ),
    ImmoBadge(
      'tycoon',
      'Magnat',
      'ruby',
      'Faire 12 améliorations',
      minUpgrades: 12,
    ),
    ImmoBadge(
      'skyscraper',
      'Gratte-ciel',
      'diamond',
      'Posséder 4 maisons',
      minOwned: 4,
    ),
    ImmoBadge(
      'empire',
      'Empire',
      'black',
      'Faire 20 améliorations',
      minUpgrades: 20,
    ),
    ImmoBadge(
      'urban_legend',
      'Légende urbaine',
      'legend',
      '4 maisons, 28 améliorations',
      minOwned: 4,
      minUpgrades: 28,
    ),
  ];

  static ImmoBadge byId(String id) =>
      badges.firstWhere((badge) => badge.id == id);
}

/// Niveau immobilier : 1 + nombre de badges débloqués, plafonné à 10.
int immoLevel(Set<String> badges) {
  final level = 1 + badges.length;
  return level > 10 ? 10 : level;
}

/// Seule la carte Base est ouverte au départ ; les badges débloquent les suivantes.
bool isCardUnlocked(ImmoCard card, Set<String> badges) =>
    card.level <= immoLevel(badges);
