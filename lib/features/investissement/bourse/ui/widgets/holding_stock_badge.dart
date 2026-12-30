import 'package:flutter/material.dart';

class HoldingStockBadge extends StatelessWidget {
  const HoldingStockBadge({
    super.key,
    required this.isTarget,
    required this.isSealed,
    this.compact = false,
  });

  final bool isTarget;
  final bool isSealed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (!isTarget && !isSealed) return const SizedBox.shrink();
    final label = isSealed ? 'Scellé par Holding' : 'HLD';
    final tooltip = isSealed
        ? 'Scellé · Holding — Géré par la Holding'
        : 'Requis pour la Holding — min. 5 % du flottant';
    return Tooltip(
      message: tooltip,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 4 : 7,
          vertical: compact ? 1 : 3,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFF7B3F8C).withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: const Color(0xFF7B3F8C)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSealed ? Icons.lock_rounded : Icons.account_balance_rounded,
              size: compact ? 10 : 13,
              color: const Color(0xFFCB8ADD),
            ),
            const SizedBox(width: 3),
            Text(
              label,
              style: TextStyle(
                color: const Color(0xFFCB8ADD),
                fontSize: compact ? 8 : 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
