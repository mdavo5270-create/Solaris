import 'package:flutter/material.dart';

import '../../../../../core/format/money_format.dart';
import '../../application/immobilier_controller.dart';
import '../../rules/badge_rules.dart';
import '../../rules/card_rules.dart';
import '../immo_theme.dart';
import '../widgets/immo_card_visual.dart';
import '../widgets/immo_widgets.dart';

/// Écrans 4 et 5 : recto d’une carte, puis dos au toucher.
class CardDetailScreen extends StatefulWidget {
  const CardDetailScreen({
    super.key,
    required this.controller,
    required this.card,
  });

  final ImmobilierController controller;
  final ImmoCard card;

  @override
  State<CardDetailScreen> createState() => _CardDetailScreenState();
}

class _CardDetailScreenState extends State<CardDetailScreen> {
  bool _showBack = false;

  /// 450 -> « +4,5 % ».
  static String _bonus(int bps) =>
      '+${formatPercent(bps).replaceFirst(RegExp(r',?0+%$'), ' %')}';

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final badge = ImmoBadge.byId(card.badgeId);
    final advantage = card.rentBonusBps == 0
        ? 'Aucun bonus de loyer.'
        : 'Avantage : loyers ${_bonus(card.rentBonusBps)} '
              '(${_bonus(card.rentBonusBps * 3 ~/ 2)} avec le badge ${badge.name}).';
    return ImmoPage(
      controller: widget.controller,
      title: _showBack ? 'Dos de la carte' : 'Carte ${card.name}',
      builder: (context, snapshot) {
        final selected = snapshot.selectedCardId == card.id;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FlipCard(
              showBack: _showBack,
              onTap: () => setState(() => _showBack = !_showBack),
              front: ImmoCardFront(
                snapshot: snapshot,
                cardId: card.id,
                title: 'Carte ${card.name}',
              ),
              back: ImmoCardBack(snapshot: snapshot, card: card),
            ),
            const SizedBox(height: 16),
            Text(
              _showBack
                  ? 'Touchez la carte pour revenir à la face avant.'
                  : '${card.description} $advantage',
              style: const TextStyle(color: ImmoColors.muted, height: 1.4),
            ),
            const SizedBox(height: 16),
            if (!_showBack)
              ImmoButton(
                label: selected ? 'Carte sélectionnée' : 'Utiliser cette carte',
                onPressed: selected
                    ? null
                    : () async {
                        final result = await widget.controller.selectCard(
                          card.id,
                        );
                        if (context.mounted) {
                          showImmoMessage(context, result.message);
                        }
                      },
              ),
          ],
        );
      },
    );
  }
}
