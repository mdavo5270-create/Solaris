class ImmoCard {
  const ImmoCard({
    required this.id,
    required this.name,
    required this.level,
    required this.rentBonusBps,
    required this.badgeId,
    required this.description,
  });

  final String id;
  final String name;
  final int level;
  final int rentBonusBps;
  final String badgeId;
  final String description;

  static const cards = <ImmoCard>[
    ImmoCard(
      id: 'base',
      name: 'Base',
      level: 1,
      rentBonusBps: 0,
      badgeId: 'first_roof',
      description: 'La carte de départ, sobre et fiable.',
    ),
    ImmoCard(
      id: 'silver',
      name: 'Silver',
      level: 2,
      rentBonusBps: 300,
      badgeId: 'landlord',
      description:
          'L’argent évoque l’élégance et la progression. Vos affaires prennent de l’ampleur.',
    ),
    ImmoCard(
      id: 'gold',
      name: 'Gold',
      level: 3,
      rentBonusBps: 500,
      badgeId: 'rentier',
      description: 'La carte du rentier qui fait fructifier ses murs.',
    ),
    ImmoCard(
      id: 'platinum',
      name: 'Platinum',
      level: 4,
      rentBonusBps: 700,
      badgeId: 'promoter',
      description: 'Discrète et exigeante, pour le promoteur confirmé.',
    ),
    ImmoCard(
      id: 'sapphire',
      name: 'Saphir',
      level: 5,
      rentBonusBps: 900,
      badgeId: 'builder',
      description: 'Profonde comme les fondations d’un bâtisseur.',
    ),
    ImmoCard(
      id: 'emerald',
      name: 'Émeraude',
      level: 6,
      rentBonusBps: 1100,
      badgeId: 'district_master',
      description: 'Pour celui dont le nom compte dans le quartier.',
    ),
    ImmoCard(
      id: 'ruby',
      name: 'Rubis',
      level: 7,
      rentBonusBps: 1300,
      badgeId: 'tycoon',
      description: 'L’éclat des grands magnats de la pierre.',
    ),
    ImmoCard(
      id: 'diamond',
      name: 'Diamant',
      level: 8,
      rentBonusBps: 1600,
      badgeId: 'skyscraper',
      description: 'Rare et solide, à la hauteur des gratte-ciel.',
    ),
    ImmoCard(
      id: 'black',
      name: 'Black',
      level: 9,
      rentBonusBps: 2000,
      badgeId: 'empire',
      description: 'Réservée aux bâtisseurs d’empire.',
    ),
    ImmoCard(
      id: 'legend',
      name: 'Légende',
      level: 10,
      rentBonusBps: 2500,
      badgeId: 'urban_legend',
      description: 'Le sommet : votre nom est inscrit sur la ville.',
    ),
  ];

  static ImmoCard byId(String id) =>
      cards.firstWhere((card) => card.id == id, orElse: () => cards.first);

  /// Le badge lié à la carte multiplie son bonus par 1,5.
  int effectiveBonusBps(Set<String> badges) =>
      badges.contains(badgeId) ? rentBonusBps * 3 ~/ 2 : rentBonusBps;
}
