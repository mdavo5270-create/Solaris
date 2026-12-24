import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../data/models/patrimoine_models.dart';

Color rarityColor(String rarity) => switch (rarity) {
  'rare' => const Color(0xFF5EA8FF),
  'epique' => const Color(0xFFB98CFF),
  'legendaire' => AppColors.gold,
  'mythique' => AppColors.negative,
  _ => const Color(0xFFADB3BD),
};

String rarityLabel(String rarity) => switch (rarity) {
  'rare' => 'Rare',
  'epique' => 'Épique',
  'legendaire' => 'Légendaire',
  'mythique' => 'Mythique',
  _ => 'Commun',
};

IconData categoryIcon(PatrimoineCategory category) => switch (category) {
  PatrimoineCategory.voiture => Icons.directions_car_filled_outlined,
  PatrimoineCategory.aeronef => Icons.flight_rounded,
  PatrimoineCategory.yacht => Icons.sailing_outlined,
  PatrimoineCategory.moto => Icons.two_wheeler_rounded,
  PatrimoineCategory.piece => Icons.account_balance_outlined,
  PatrimoineCategory.peinture => Icons.palette_outlined,
  PatrimoineCategory.voitureRetro => Icons.time_to_leave_outlined,
  PatrimoineCategory.objetUnique => Icons.explore_outlined,
  PatrimoineCategory.bijou => Icons.diamond_outlined,
  PatrimoineCategory.timbre => Icons.local_post_office_outlined,
};

/// Photo de l’objet si elle existe, sinon écrin sombre teinté par la rareté.
class PatrimoineAssetVisual extends StatelessWidget {
  const PatrimoineAssetVisual({
    super.key,
    required this.category,
    this.rarity = 'legendaire',
    this.imageAsset,
    this.radius = 14,
  });

  final PatrimoineCategory category;
  final String rarity;
  final String? imageAsset;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final color = rarityColor(rarity);
    final placeholder = DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.35),
          radius: 1.1,
          colors: [
            Color.alphaBlend(color.withValues(alpha: 0.26), AppColors.elevated),
            AppColors.surface,
            const Color(0xFF07070A),
          ],
          stops: const [0, 0.6, 1],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, box) => Center(
          child: Icon(
            categoryIcon(category),
            size: (box.biggest.shortestSide * 0.46).clamp(18.0, 96.0),
            color: color.withValues(alpha: 0.92),
          ),
        ),
      ),
    );
    final path = imageAsset;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: path == null
          ? placeholder
          : Image.asset(
              path,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => placeholder,
            ),
    );
  }
}
