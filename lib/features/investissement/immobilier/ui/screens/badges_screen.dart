import 'package:flutter/material.dart';

import '../../application/immobilier_controller.dart';
import '../../rules/badge_rules.dart';
import '../../rules/card_rules.dart';
import '../immo_theme.dart';
import '../widgets/immo_widgets.dart';

/// Écran 6 : badges.
class BadgesScreen extends StatelessWidget {
  const BadgesScreen({super.key, required this.controller});

  final ImmobilierController controller;

  @override
  Widget build(BuildContext context) => ImmoPage(
    controller: controller,
    title: 'Badges',
    builder: (context, snapshot) => ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            'Niveau immobilier ${snapshot.level}',
            style: const TextStyle(color: ImmoColors.muted),
          ),
        ),
        for (final badge in ImmoBadge.badges)
          ImmoTile(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(badge.name),
              subtitle: Text(
                '${ImmoCard.byId(badge.cardId).name} · ${badge.condition}',
              ),
              trailing: Icon(
                snapshot.badges.contains(badge.id)
                    ? Icons.workspace_premium_rounded
                    : Icons.lock_outline_rounded,
                color: ImmoColors.gold,
              ),
            ),
          ),
      ],
    ),
  );
}
