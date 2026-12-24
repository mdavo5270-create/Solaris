import 'package:flutter/material.dart';

import '../../rules/badge_rules.dart';
import '../immo_theme.dart';

class ImmoBadgeSlot extends StatelessWidget {
  const ImmoBadgeSlot({
    super.key,
    required this.badgeId,
    required this.unlocked,
    required this.active,
    this.size = 22,
    this.image,
  });

  final String? badgeId;
  final bool unlocked;
  final bool active;
  final double size;
  final Widget? image;

  @override
  Widget build(BuildContext context) {
    if (badgeId == null) return SizedBox.square(dimension: size);
    final badge = ImmoBadge.byId(badgeId!);
    final color = active ? ImmoColors.gold : ImmoColors.muted;
    return Semantics(
      label: unlocked ? 'Badge ${badge.name}' : 'Badge verrouillé',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: active
              ? ImmoColors.gold.withValues(alpha: 0.18)
              : Colors.black26,
          border: Border.all(
            color: active
                ? ImmoColors.gold
                : ImmoColors.muted.withValues(alpha: 0.55),
            width: active ? 1.5 : 1,
          ),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: ImmoColors.gold.withValues(alpha: 0.65),
                    blurRadius: 8,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        clipBehavior: Clip.antiAlias,
        child: Center(
          child:
              image ??
              Icon(
                !unlocked
                    ? Icons.lock_outline_rounded
                    : Icons.workspace_premium_rounded,
                size: size * 0.62,
                color: color,
              ),
        ),
      ),
    );
  }
}
