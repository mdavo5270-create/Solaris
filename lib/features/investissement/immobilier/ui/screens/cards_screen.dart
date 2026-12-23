import 'package:flutter/material.dart';

import '../../application/immobilier_controller.dart';
import '../../rules/badge_rules.dart';
import '../../rules/card_rules.dart';
import '../immo_theme.dart';
import '../widgets/immo_widgets.dart';
import 'card_detail_screen.dart';

/// Écran 3 : mes cartes (10 niveaux).
class ImmoCardsScreen extends StatelessWidget {
  const ImmoCardsScreen({super.key, required this.controller});

  final ImmobilierController controller;

  @override
  Widget build(BuildContext context) => ImmoPage(
    controller: controller,
    title: 'Mes cartes',
    builder: (context, snapshot) => ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final card in ImmoCard.cards)
          Builder(
            builder: (context) {
              final selected = card.id == snapshot.selectedCardId;
              final unlocked = isCardUnlocked(card, snapshot.badges);
              return ImmoTile(
                onTap: unlocked
                    ? () => pushImmo(
                        context,
                        CardDetailScreen(controller: controller, card: card),
                      )
                    : null,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Carte ${card.name}'),
                  subtitle: Text(
                    selected
                        ? 'Sélectionnée'
                        : unlocked
                        ? 'Débloquée'
                        : 'Niveau immobilier ${card.level} requis',
                  ),
                  trailing: Icon(
                    selected
                        ? Icons.check_rounded
                        : unlocked
                        ? Icons.chevron_right_rounded
                        : Icons.lock_outline_rounded,
                    color: ImmoColors.gold,
                  ),
                ),
              );
            },
          ),
      ],
    ),
  );
}
