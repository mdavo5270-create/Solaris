enum ConstructionResource {
  builders('builders', 'Constructeurs', 'person_outline_rounded', 'personnes'),
  metal('metal', 'Métal', 'hardware_outlined', 't'),
  wood('wood', 'Bois', 'forest_outlined', 'm³'),
  concrete('concrete', 'Béton', 'view_quilt_outlined', 'm³');

  const ConstructionResource(this.id, this.label, this.iconName, this.unit);

  final String id;
  final String label;
  final String iconName;
  final String unit;

  static ConstructionResource fromId(String id) => values.firstWhere(
    (resource) => resource.id == id,
    orElse: () =>
        throw FormatException('Ressource Construction inconnue : $id'),
  );
}

class ConstructionBuilding {
  const ConstructionBuilding({
    required this.id,
    required this.name,
    required this.durationHours,
    required this.woodM3,
    required this.concreteM3,
    required this.metalTons,
    required this.builders,
    required this.siteFeesLira,
    required this.totalCostLira,
    required this.salePriceLira,
    required this.profitLira,
    required this.unlockDelivered,
    required this.unlockCapitalizationLira,
  });

  final String id;
  final String name;
  final int durationHours;
  final int woodM3;
  final int concreteM3;
  final int metalTons;
  final int builders;
  final int siteFeesLira;
  final int totalCostLira;
  final int salePriceLira;
  final int profitLira;
  final int unlockDelivered;
  final int unlockCapitalizationLira;

  int quantityFor(ConstructionResource resource) => switch (resource) {
    ConstructionResource.builders => builders,
    ConstructionResource.metal => metalTons,
    ConstructionResource.wood => woodM3,
    ConstructionResource.concrete => concreteM3,
  };

  int get totalCostMinor => totalCostLira * 100;
  int get salePriceMinor => salePriceLira * 100;
  int get profitMinor => profitLira * 100;
  int get siteFeesMinor => siteFeesLira * 100;
  int get unlockCapitalizationMinor => unlockCapitalizationLira * 100;
  int get durationMs => durationHours * Duration.millisecondsPerHour;
}

class ConstructionCatalog {
  const ConstructionCatalog({
    required this.unitPricesLira,
    required this.creationCostLira,
    required this.renameCostLira,
    required this.closureRefundBps,
    required this.buildings,
  });

  final Map<ConstructionResource, int> unitPricesLira;
  final int creationCostLira;
  final int renameCostLira;
  final int closureRefundBps;
  final List<ConstructionBuilding> buildings;

  int get creationCostMinor => creationCostLira * 100;
  int get renameCostMinor => renameCostLira * 100;

  int unitPriceMinor(ConstructionResource resource) =>
      unitPricesLira[resource]! * 100;

  ConstructionBuilding building(String id) => buildings.firstWhere(
    (building) => building.id == id,
    orElse: () => throw StateError('Bâtiment Construction inconnu : $id'),
  );
}

class ConstructionCompany {
  const ConstructionCompany({
    required this.name,
    required this.startedAtMs,
    required this.capitalizationMinor,
  });

  final String name;
  final int startedAtMs;
  final int capitalizationMinor;
}

class ConstructionJob {
  const ConstructionJob({
    required this.id,
    required this.building,
    required this.startedAtMs,
    required this.endsAtMs,
    required this.costMinor,
    required this.saleMinor,
    required this.profitMinor,
    required this.sold,
  });

  final int id;
  final ConstructionBuilding building;
  final int startedAtMs;
  final int endsAtMs;
  final int costMinor;
  final int saleMinor;
  final int profitMinor;
  final bool sold;

  bool isReadyAt(int nowMs) => !sold && nowMs >= endsAtMs;
}

class ConstructionSnapshot {
  const ConstructionSnapshot({
    required this.nowMs,
    required this.balanceMinor,
    required this.inventory,
    required this.jobs,
    required this.deliveredJobs,
    required this.totalGainsMinor,
    required this.averageProfitPerHourMinor,
    this.company,
    this.clockRollback = false,
  });

  final int nowMs;
  final int balanceMinor;
  final Map<ConstructionResource, int> inventory;
  final List<ConstructionJob> jobs;
  final int deliveredJobs;
  final int totalGainsMinor;
  final int averageProfitPerHourMinor;
  final ConstructionCompany? company;
  final bool clockRollback;

  bool get hasCompany => company != null;
  int get capitalizationMinor => company?.capitalizationMinor ?? 0;

  int resourceQuantity(ConstructionResource resource) =>
      inventory[resource] ?? 0;

  List<ConstructionJob> get jobsInProgress =>
      jobs.where((job) => !job.sold).toList(growable: false);

  List<ConstructionJob> get jobsBuilding => jobs
      .where((job) => !job.sold && !job.isReadyAt(nowMs))
      .toList(growable: false);

  List<ConstructionJob> get jobsReady =>
      jobs.where((job) => job.isReadyAt(nowMs)).toList(growable: false);
}

enum ConstructionOperationResult {
  success,
  insufficientFunds,
  insufficientResources,
  locked,
  alreadyExists,
  noSlots,
  invalidInput,
  notFound,
  notReady,
  clockRollback,
}
