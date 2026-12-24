import 'package:flutter/material.dart';

import '../../../../../core/format/money_format.dart';
import '../../application/immobilier_controller.dart';
import '../../contracts/immo_models.dart';
import '../../rules/upgrade_rules.dart';
import '../immo_theme.dart';
import '../widgets/immo_widgets.dart';
import 'upgrades_screen.dart';

/// Écran 12 : mon bien.
class OwnedPropertyScreen extends StatelessWidget {
  const OwnedPropertyScreen({
    super.key,
    required this.controller,
    required this.propertyId,
  });

  final ImmobilierController controller;
  final String propertyId;

  Future<void> _sell(BuildContext context, OwnedProperty item) async {
    final snapshot = controller.snapshot!;
    final netProceeds = saleProceedsMinor(
      item.valueMinor,
      feeDiscountBps: snapshot.saleFeeDiscountBps,
    );
    final saleFee = item.valueMinor - netProceeds;
    final effectiveFeeBps = effectiveSaleFeeBps(
      feeDiscountBps: snapshot.saleFeeDiscountBps,
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmer la vente'),
        content: Text(
          'Vendre ${item.property.name} ?\n'
          'Valeur : ${formatLira(item.valueMinor)}\n'
          'Frais de vente (${_percent(effectiveFeeBps)}) : '
          '${formatLira(saleFee)}\n'
          'Montant net crédité : ${formatLira(netProceeds)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final result = await controller.sell(propertyId);
    messenger.showSnackBar(SnackBar(content: Text(result.message)));
    if (result == ImmoResult.done) navigator.pop();
  }

  String _percent(int bps) => '${bps ~/ 100},${(bps % 100) ~/ 10} %';

  @override
  Widget build(BuildContext context) => ImmoPage(
    controller: controller,
    title: 'Mon bien',
    builder: (context, snapshot) {
      final item = snapshot.owned[propertyId];
      if (item == null) return const Center(child: Text('Bien vendu.'));
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SizedBox(
            height: 200,
            child: PropertyArt(variant: item.property.rank),
          ),
          const SizedBox(height: 12),
          Text(
            item.property.name,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          const Text(
            'Valeur actuelle',
            style: TextStyle(color: ImmoColors.muted),
          ),
          PriceText(item.valueMinor, size: 24),
          const SizedBox(height: 6),
          Text('Loyer : ${formatLira(snapshot.rentOf(item))} / mois'),
          Text('Plus-value : ${formatLira(item.capitalGainMinor)}'),
          const SizedBox(height: 16),
          ImmoButton(
            label:
                'Améliorations (${item.upgrades.length}/${UpgradeType.values.length})',
            onPressed: () => pushImmo(
              context,
              UpgradesScreen(controller: controller, propertyId: propertyId),
            ),
          ),
          const SizedBox(height: 8),
          ImmoButton(
            label: 'Vendre',
            secondary: true,
            onPressed: () => _sell(context, item),
          ),
        ],
      );
    },
  );
}
