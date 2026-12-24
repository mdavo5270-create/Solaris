import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/format/money_format.dart';
import '../../contracts/immo_models.dart';
import '../../rules/card_rules.dart';
import '../immo_theme.dart';
import 'immo_badge_slot.dart';

class ImmoCardShell extends StatelessWidget {
  const ImmoCardShell({super.key, required this.cardId, required this.child});

  final String cardId;
  final Widget child;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1.68,
    child: Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: cardGradients[cardId]!,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: ImmoColors.borderStrong),
      ),
      child: child,
    ),
  );
}

class ImmoCardFront extends StatelessWidget {
  const ImmoCardFront({
    super.key,
    required this.snapshot,
    required this.cardId,
    required this.title,
    this.onOpenServices,
    this.onFlip,
  });

  final ImmoSnapshot snapshot;
  final String cardId;
  final String title;
  final VoidCallback? onOpenServices;
  final VoidCallback? onFlip;

  @override
  Widget build(BuildContext context) => ImmoCardShell(
    cardId: cardId,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            if (onOpenServices != null)
              IconButton(
                tooltip: 'Services',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 36,
                  height: 36,
                ),
                padding: EdgeInsets.zero,
                onPressed: onOpenServices,
                icon: const Icon(Icons.grid_view_rounded),
              ),
          ],
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            formatLira(snapshot.balanceMinor),
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    snapshot.playerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Compte ${snapshot.maskedAccount}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
            if (onFlip != null)
              IconButton(
                tooltip: 'Sans contact',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 36,
                  height: 36,
                ),
                padding: EdgeInsets.zero,
                onPressed: onFlip,
                icon: const Icon(
                  Icons.contactless_outlined,
                  color: Colors.white70,
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class ImmoCardBack extends StatelessWidget {
  const ImmoCardBack({
    super.key,
    required this.snapshot,
    required this.card,
    this.onFlip,
  });

  final ImmoSnapshot snapshot;
  final ImmoCard card;
  final VoidCallback? onFlip;

  @override
  Widget build(BuildContext context) {
    final equipped = snapshot.equippedBadgeSlotsFor(card.id).entries.toList()
      ..sort((left, right) => left.value.compareTo(right.value));
    final isActive = snapshot.selectedCardId == card.id;
    return ImmoCardShell(
      cardId: card.id,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(height: 26, color: Colors.black87),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              snapshot.maskedCardNumber(card.id),
              style: const TextStyle(
                letterSpacing: 3,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (equipped.isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var index = 0; index < 10; index++)
                  Builder(
                    builder: (context) {
                      String? badgeId;
                      for (final entry in equipped) {
                        if (entry.value == index) {
                          badgeId = entry.key;
                          break;
                        }
                      }
                      return ImmoBadgeSlot(
                        badgeId: badgeId,
                        unlocked: badgeId != null,
                        active: isActive,
                        size: 20,
                      );
                    },
                  ),
              ],
            ),
          ],
          Row(
            children: [
              Icon(
                equipped.isNotEmpty
                    ? Icons.workspace_premium_rounded
                    : Icons.workspace_premium_outlined,
                color: equipped.isNotEmpty && isActive
                    ? ImmoColors.gold
                    : ImmoColors.muted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${equipped.length} / ${card.maxBadgeSlots} badges équipés'
                  '\nCarte ${card.name}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10),
                ),
              ),
              if (onFlip != null)
                IconButton(
                  tooltip: 'Sans contact',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 36,
                    height: 36,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: onFlip,
                  icon: const Icon(
                    Icons.contactless_outlined,
                    color: Colors.white70,
                  ),
                ),
            ],
          ),
          Text(
            snapshot.playerName,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class FlipCard extends StatelessWidget {
  const FlipCard({
    super.key,
    required this.showBack,
    required this.front,
    required this.back,
  });

  final bool showBack;
  final Widget front;
  final Widget back;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: showBack ? 1 : 0),
    duration: const Duration(milliseconds: 480),
    builder: (context, progress, _) {
      final isBack = progress >= 0.5;
      final angle = (isBack ? 1 - progress : progress) * math.pi;
      return Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.001)
          ..rotateY(angle),
        child: isBack ? back : front,
      );
    },
  );
}
