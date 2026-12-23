import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/format/money_format.dart';
import '../../contracts/immo_models.dart';
import '../../rules/badge_rules.dart';
import '../../rules/card_rules.dart';
import '../immo_theme.dart';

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
  });

  final ImmoSnapshot snapshot;
  final String cardId;
  final String title;
  final VoidCallback? onOpenServices;

  @override
  Widget build(BuildContext context) => ImmoCardShell(
    cardId: cardId,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            if (onOpenServices != null)
              IconButton(
                tooltip: 'Services',
                visualDensity: VisualDensity.compact,
                onPressed: onOpenServices,
                icon: const Icon(Icons.grid_view_rounded),
              ),
          ],
        ),
        const Spacer(),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            formatLira(snapshot.balanceMinor),
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    snapshot.playerName,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Compte ${snapshot.maskedAccount}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
            const Icon(Icons.contactless_outlined, color: Colors.white70),
          ],
        ),
      ],
    ),
  );
}

class ImmoCardBack extends StatelessWidget {
  const ImmoCardBack({super.key, required this.snapshot, required this.card});

  final ImmoSnapshot snapshot;
  final ImmoCard card;

  @override
  Widget build(BuildContext context) {
    final badge = ImmoBadge.byId(card.badgeId);
    return ImmoCardShell(
      cardId: card.id,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(height: 26, color: Colors.black87),
          const SizedBox(height: 10),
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
          const Spacer(),
          Row(
            children: [
              Icon(
                snapshot.badges.contains(badge.id)
                    ? Icons.workspace_premium_rounded
                    : Icons.lock_outline_rounded,
                color: ImmoColors.gold,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Badge ${badge.name}\nExclusif à la carte ${card.name}',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            snapshot.playerName,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

/// Retourne la carte au toucher.
class FlipCard extends StatelessWidget {
  const FlipCard({
    super.key,
    required this.showBack,
    required this.onTap,
    required this.front,
    required this.back,
  });

  final bool showBack;
  final VoidCallback onTap;
  final Widget front;
  final Widget back;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: TweenAnimationBuilder<double>(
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
    ),
  );
}
