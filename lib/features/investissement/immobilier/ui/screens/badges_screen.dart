import 'package:flutter/material.dart';

import '../../../../../core/format/money_format.dart';
import '../../application/immobilier_controller.dart';
import '../../contracts/immo_models.dart';
import '../../rules/badge_rules.dart';
import '../immo_theme.dart';
import '../widgets/immo_widgets.dart';
import '../widgets/immo_badge_slot.dart';

/// Écran 6 : badges.
class BadgesScreen extends StatelessWidget {
  const BadgesScreen({super.key, required this.controller});

  final ImmobilierController controller;

  Future<void> _toggleBadge(
    BuildContext context,
    ImmoSnapshot snapshot,
    String badgeId,
    bool isEquipped,
  ) async {
    final card = snapshot.selectedCard;
    int? slotIndex;
    if (!isEquipped) {
      final occupied = snapshot.equippedBadgeSlotsFor(card.id).values.toSet();
      final available = [
        for (var index = 0; index < card.maxBadgeSlots; index++)
          if (!occupied.contains(index)) index,
      ];
      if (available.isEmpty) {
        showImmoMessage(
          context,
          'La carte ${card.name} est pleine. Retirez un badge ou choisissez une carte avec plus d’emplacements.',
        );
        return;
      }
      slotIndex = await showModalBottomSheet<int>(
        context: context,
        backgroundColor: ImmoColors.card,
        builder: (context) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(16),
            children: [
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'Choisir un emplacement',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              for (final index in available)
                ListTile(
                  title: Text('Emplacement ${index + 1}'),
                  trailing: const Icon(Icons.add_circle_outline_rounded),
                  onTap: () => Navigator.pop(context, index),
                ),
            ],
          ),
        ),
      );
      if (slotIndex == null || !context.mounted) return;
    }

    final result = await controller.toggleEquippedBadge(
      cardId: card.id,
      badgeId: badgeId,
      slotIndex: slotIndex,
    );
    if (context.mounted) showImmoMessage(context, result.message);
  }

  @override
  Widget build(BuildContext context) => ImmoPage(
    controller: controller,
    title: 'Badges',
    builder: (context, snapshot) {
      final equipped = snapshot.equippedBadgesFor(snapshot.selectedCardId);
      return ListView(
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
            Builder(
              builder: (context) {
                final unlocked = snapshot.badges.contains(badge.id);
                final isEquipped = equipped.contains(badge.id);
                final progress = badge.progress(snapshot.badgeProgressState);
                return ImmoTile(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ImmoBadgeSlot(
                            badgeId: badge.id,
                            unlocked: unlocked,
                            active: isEquipped,
                            size: 36,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              badge.name,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: isEquipped
                                    ? ImmoColors.gold
                                    : unlocked
                                    ? ImmoColors.text
                                    : ImmoColors.muted,
                              ),
                            ),
                          ),
                          if (!unlocked)
                            const Icon(
                              Icons.lock_outline_rounded,
                              color: ImmoColors.muted,
                            )
                          else if (isEquipped)
                            const Icon(
                              Icons.workspace_premium_rounded,
                              color: ImmoColors.gold,
                            )
                          else
                            const Icon(
                              Icons.check_circle_outline_rounded,
                              color: ImmoColors.muted,
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Condition : ${badge.condition}',
                        style: const TextStyle(color: ImmoColors.muted),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Avantage : ${_advantages(badge)}',
                        style: TextStyle(
                          color: unlocked ? ImmoColors.gold : ImmoColors.text,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final metric in progress.metrics) ...[
                        Text(
                          '${metric.label} : '
                          '${_metricValue(metric.current, metric.isCurrency)} / '
                          '${_metricValue(metric.target, metric.isCurrency)}',
                          style: const TextStyle(
                            color: ImmoColors.muted,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        LinearProgressIndicator(
                          value: metric.target == 0
                              ? 1
                              : (metric.current.clamp(0, metric.target) /
                                    metric.target),
                          color: isEquipped
                              ? ImmoColors.gold
                              : ImmoColors.borderStrong,
                          backgroundColor: ImmoColors.card,
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (unlocked)
                        Align(
                          alignment: Alignment.centerRight,
                          child: isEquipped
                              ? OutlinedButton(
                                  onPressed: () => _toggleBadge(
                                    context,
                                    snapshot,
                                    badge.id,
                                    true,
                                  ),
                                  child: const Text('Retirer'),
                                )
                              : FilledButton(
                                  onPressed: () => _toggleBadge(
                                    context,
                                    snapshot,
                                    badge.id,
                                    false,
                                  ),
                                  child: const Text('Équiper'),
                                ),
                        ),
                    ],
                  ),
                );
              },
            ),
        ],
      );
    },
  );

  static String _metricValue(int value, bool currency) =>
      currency ? formatLira(value) : '$value';

  static String _advantages(ImmoBadge badge) {
    final parts = <String>[];
    if (badge.rentBonusBps > 0) {
      parts.add('+${_percent(badge.rentBonusBps)} de loyer');
    }
    if (badge.upgradeDiscountBps > 0) {
      parts.add('-${_percent(badge.upgradeDiscountBps)} sur les travaux');
    }
    if (badge.saleFeeDiscountBps > 0) {
      parts.add('-${_percent(badge.saleFeeDiscountBps)} de frais de vente');
    }
    return parts.join(' · ');
  }

  static String _percent(int bps) => '${bps ~/ 100},${(bps % 100) ~/ 10} %';
}
