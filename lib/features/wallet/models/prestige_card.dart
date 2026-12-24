import 'package:flutter/material.dart';

import '../rules/wallet_card_rules.dart';

class PrestigeCard {
  const PrestigeCard({
    required this.id,
    required this.name,
    required this.lastFour,
    required this.unlockThresholdMinor,
    required this.description,
    required this.colors,
    required this.accentColor,
  });

  final String id;
  final String name;
  final String lastFour;
  final int unlockThresholdMinor;
  final String description;
  final List<Color> colors;
  final Color accentColor;

  String get demoNumber => '0000 0000 0000 $lastFour';
  int? get earningsCapMinor => walletCardEarningsCapMinor(id);

  static const cards = <PrestigeCard>[
    PrestigeCard(
      id: 'base',
      name: 'Base',
      lastFour: '3264',
      unlockThresholdMinor: 0,
      description:
          'La carte de départ : sobre et fiable. Elle accompagne vos premiers pas et vos premiers placements.',
      colors: [Color(0xFF17191D), Color(0xFF34373C), Color(0xFF101113)],
      accentColor: Color(0xFFB8BEC7),
    ),
    PrestigeCard(
      id: 'silver',
      name: 'Silver',
      lastFour: '4471',
      unlockThresholdMinor: 10000000,
      description:
          'L’argent évoque l’élégance et la progression. Elle montre que vos affaires commencent à prendre de l’ampleur.',
      colors: [Color(0xFF29313A), Color(0xFF87919C), Color(0xFF252A30)],
      accentColor: Color(0xFFD4DCE5),
    ),
    PrestigeCard(
      id: 'gold',
      name: 'Gold',
      lastFour: '5820',
      unlockThresholdMinor: 100000000,
      description:
          'La carte dorée est synonyme de chic, de raffinement et de prestige. Son éclat évoque l’abondance et le succès.',
      colors: [Color(0xFF5A421C), Color(0xFFB7924C), Color(0xFF392A15)],
      accentColor: Color(0xFFFFD780),
    ),
    PrestigeCard(
      id: 'platinum',
      name: 'Platinum',
      lastFour: '6193',
      unlockThresholdMinor: 1000000000,
      description:
          'Discrète et exigeante, elle distingue l’investisseur expérimenté, qui mise sur la maîtrise plutôt que sur l’apparence.',
      colors: [Color(0xFF263440), Color(0xFF758A99), Color(0xFF17212B)],
      accentColor: Color(0xFFB9D2E2),
    ),
    PrestigeCard(
      id: 'diamond',
      name: 'Diamant',
      lastFour: '7046',
      unlockThresholdMinor: 10000000000,
      description:
          'Rare comme la pierre dont elle porte le nom, elle symbolise la solidité, la brillance et l’excellence.',
      colors: [Color(0xFF173844), Color(0xFF55A5B5), Color(0xFF12242E)],
      accentColor: Color(0xFF9CEBFA),
    ),
    PrestigeCard(
      id: 'black',
      name: 'Black de luxe',
      lastFour: '8888',
      unlockThresholdMinor: 100000000000,
      description:
          'Le sommet de la gamme. Réservée dans l’esprit à l’élite, elle exprime la réussite absolue avec une élégance feutrée.',
      colors: [Color(0xFF090A0C), Color(0xFF28292C), Color(0xFF050505)],
      accentColor: Color(0xFFE7D7B3),
    ),
  ];
}
