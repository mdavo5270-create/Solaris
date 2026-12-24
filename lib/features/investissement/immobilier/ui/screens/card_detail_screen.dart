import 'package:flutter/material.dart';

import '../../../../../core/format/money_format.dart';
import '../../application/immobilier_controller.dart';
import '../../rules/badge_rules.dart';
import '../../rules/card_rules.dart';
import '../immo_theme.dart';
import '../widgets/immo_badge_slot.dart';
import '../widgets/immo_card_visual.dart';
import '../widgets/immo_widgets.dart';

/// Détail et conditions de déblocage d’une carte.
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
  static String _bonus(int bps) => '+${(bps ~/ 100)},${((bps % 100) ~/ 10)} %';

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final advantage = card.rentBonusBps == 0
        ? 'Aucun bonus de loyer.'
        : 'Bonus propre à la carte : loyers ${_bonus(card.rentBonusBps)}.';
    return ImmoPage(
      controller: widget.controller,
      title: _showBack ? 'Dos de la carte' : 'Carte ${card.name}',
      builder: (context, snapshot) {
        final cardUnlocked = isCardUnlocked(card, snapshot.badges);
        final selected = snapshot.selectedCardId == card.id;
        final equipped = snapshot.equippedBadgesFor(card.id);
        final slotsFull = equipped.length >= card.maxBadgeSlots;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FlipCard(
              showBack: _showBack,
              front: ImmoCardFront(
                snapshot: snapshot,
                cardId: card.id,
                title: 'Carte ${card.name}',
                onFlip: () => setState(() => _showBack = !_showBack),
              ),
              back: ImmoCardBack(
                snapshot: snapshot,
                card: card,
                onFlip: () => setState(() => _showBack = !_showBack),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              !cardUnlocked
                  ? 'Carte verrouillée. Condition : '
                        '${ImmoBadge.byId(card.badgeId).condition}'
                  : _showBack
                  ? 'Appuyez sur Sans contact pour revenir à la face avant.'
                  : '${card.description} $advantage',
              style: const TextStyle(color: ImmoColors.muted, height: 1.4),
            ),
            const SizedBox(height: 8),
            Text(
              card.earningsCapMinor == null
                  ? 'Plafond des loyers et gains : illimité.'
                  : 'Plafond des loyers et gains crédités : '
                        '${formatLira(card.earningsCapMinor!)} de solde.',
              style: const TextStyle(color: ImmoColors.gold, height: 1.4),
            ),
            const SizedBox(height: 16),
            if (cardUnlocked && !_showBack)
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
            if (cardUnlocked) ...[
              const SizedBox(height: 18),
              Text(
                'Badges équipés : ${equipped.length} / ${card.maxBadgeSlots}',
                style: const TextStyle(
                  color: ImmoColors.gold,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
            ],
            for (final badge in ImmoBadge.badges)
              Builder(
                builder: (context) {
                  final badgeUnlocked = snapshot.badges.contains(badge.id);
                  final active = equipped.contains(badge.id);
                  final canToggle =
                      cardUnlocked && badgeUnlocked && (active || !slotsFull);
                  return ImmoTile(
                    onTap: canToggle
                        ? () async {
                            final result = await widget.controller
                                .toggleEquippedBadge(
                                  cardId: card.id,
                                  badgeId: badge.id,
                                );
                            if (context.mounted) {
                              showImmoMessage(context, result.message);
                            }
                          }
                        : null,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: ImmoBadgeSlot(
                        badgeId: badge.id,
                        unlocked: badgeUnlocked,
                        active: active,
                        size: 34,
                      ),
                      title: Text(
                        badge.name,
                        style: TextStyle(
                          color: active
                              ? ImmoColors.gold
                              : badgeUnlocked
                              ? ImmoColors.text
                              : ImmoColors.muted,
                        ),
                      ),
                      subtitle: Text(
                        !badgeUnlocked
                            ? 'Verrouillé · ${badge.condition}'
                            : active
                            ? 'Équipé · toucher pour retirer'
                            : slotsFull
                            ? 'Emplacements pleins'
                            : 'Débloqué · toucher pour équiper',
                        style: const TextStyle(color: ImmoColors.muted),
                      ),
                      trailing: Text(
                        !badgeUnlocked
                            ? 'Verrouillé'
                            : active
                            ? 'Retirer'
                            : slotsFull
                            ? 'Complet'
                            : 'Équiper',
                        style: TextStyle(
                          color: active ? ImmoColors.gold : ImmoColors.muted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}
