class PropertyDefinition {
  const PropertyDefinition({
    required this.id,
    required this.rank,
    required this.tier,
    required this.name,
    required this.district,
    required this.city,
    required this.priceMinor,
    required this.bedrooms,
    required this.bathrooms,
    required this.areaM2,
    this.garages,
  });

  factory PropertyDefinition.fromJson(Map<String, Object?> json) =>
      PropertyDefinition(
        id: json['id']! as String,
        rank: json['rank']! as int,
        tier: json['tier']! as int,
        name: json['name']! as String,
        district: json['district']! as String,
        city: json['city']! as String,
        priceMinor: json['priceMinor']! as int,
        bedrooms: json['bedrooms']! as int,
        bathrooms: json['bathrooms']! as int,
        areaM2: json['areaM2']! as int,
        garages: json['garages'] as int?,
      );

  final String id;
  final int rank;
  final int tier;
  final String name;
  final String district;
  final String city;
  final int priceMinor;
  final int bedrooms;
  final int bathrooms;
  final int areaM2;
  final int? garages;

  String get location => '$district, $city';

  String get about => switch (tier) {
    1 => 'Un premier investissement compact et facile à louer.',
    2 =>
      'Belle propriété aux espaces ouverts, grandes baies vitrées et extérieur soigné.',
    3 => 'Une adresse de prestige aux prestations haut de gamme.',
    4 => 'Une demeure d’exception dans un quartier très recherché.',
    5 => 'Un palais rare, réservé aux plus grandes fortunes.',
    6 => 'Un domaine privé ou une tour résidentielle hors du commun.',
    _ => 'Un monument mondial qui domine la ville.',
  };

  List<String> get amenities => switch (tier) {
    1 => const ['Internet', 'Interphone', 'Chauffage'],
    2 => const ['Terrasse', 'Clim', 'Sécurité'],
    3 || 4 => const ['Clim', 'Sécurité', 'Terrasse', 'Parking'],
    _ => const ['Clim', 'Sécurité', 'Conciergerie', 'Parking'],
  };
}
