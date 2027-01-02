/// Constantes de jeu du module Business. Aucun import d'interface.
enum BusinessCategory {
  restaurant('Restaurant'),
  boulangerie('Boulangerie'),
  boutique('Boutique'),
  transport('Transport'),
  technologie('Technologie'),
  construction('Construction'),
  agriculture('Agriculture'),
  hotel('Hôtel'),
  holding('Société holding'),
  banque('Banque');

  const BusinessCategory(this.label);

  final String label;
}

class BusinessMerge {
  const BusinessMerge(this.name, this.requires);

  final String name;
  final List<BusinessCategory> requires;
}

abstract final class BusinessConfig {
  static const startingSlots = 3;
  static const maxSlots = 8;

  /// Prix du premier emplacement acheté : 1 000,00 Lira.
  static const firstSlotPriceMinor = 100000;

  /// Chaque achat renchérit le suivant de 30 %.
  static const slotGrowthPercent = 30;

  static const merges = <BusinessMerge>[
    BusinessMerge('Groupe Hôtelier', [
      BusinessCategory.hotel,
      BusinessCategory.restaurant,
    ]),
    BusinessMerge('Chaîne Alimentaire', [
      BusinessCategory.agriculture,
      BusinessCategory.boulangerie,
      BusinessCategory.boutique,
    ]),
    BusinessMerge('Bâtiment et Logistique', [
      BusinessCategory.construction,
      BusinessCategory.transport,
    ]),
  ];
}
