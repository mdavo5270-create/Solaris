import 'package:flutter/material.dart';

import '../../../../../core/format/money_format.dart';
import '../../application/immobilier_controller.dart';
import '../../rules/upgrade_rules.dart';
import '../immo_theme.dart';
import '../widgets/immo_widgets.dart';

/// Écran 13 : les 7 améliorations d’un bien.
class UpgradesScreen extends StatelessWidget {
  const UpgradesScreen({
    super.key,
    required this.controller,
    required this.propertyId,
  });

  final ImmobilierController controller;
  final String propertyId;

  @override
  Widget build(BuildContext context) => ImmoPage(
    controller: controller,
    title: 'Améliorations',
    builder: (context, snapshot) {
      final item = snapshot.owned[propertyId];
      if (item == null) return const Center(child: Text('Bien vendu.'));
      final discountBps = snapshot.upgradeDiscountBps;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final type in UpgradeType.values)
            ImmoTile(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(type.label),
                subtitle: Text(
                  'Coût ${formatLira(type.costMinor(item.purchasePriceMinor, discountBps: discountBps))}'
                  '${discountBps > 0 ? ' · réduction travaux incluse' : ''}'
                  ' · valeur +${type.gainBps ~/ 100} %',
                  style: const TextStyle(color: ImmoColors.muted),
                ),
                trailing: TextButton(
                  key: ValueKey('upgrade_${type.id}'),
                  onPressed: item.upgrades.contains(type)
                      ? null
                      : () async {
                          final result = await controller.upgrade(
                            propertyId,
                            type.id,
                          );
                          if (context.mounted) {
                            showImmoMessage(context, result.message);
                          }
                        },
                  child: Text(
                    item.upgrades.contains(type) ? 'Fait ✓' : 'Faire',
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}
