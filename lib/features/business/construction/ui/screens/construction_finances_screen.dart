import 'package:flutter/material.dart';

import '../construction_controller.dart';
import '../construction_format.dart';
import '../widgets/construction_widgets.dart';

class ConstructionFinancesScreen extends StatelessWidget {
  const ConstructionFinancesScreen({
    super.key,
    required this.controller,
    required this.onRenamed,
    required this.onClosed,
  });

  final ConstructionController controller;
  final VoidCallback onRenamed;
  final VoidCallback onClosed;

  Future<void> _close(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: ConstructionColors.card,
        title: const Text(
          'Fermer l’entreprise ?',
          style: TextStyle(color: ConstructionColors.text),
        ),
        content: const Text(
          'Cette action est définitive. Les chantiers en cours et le stock de ressources seront perdus. La capitalisation sera remboursée à hauteur de 30 % sur le Compte Business.',
          style: TextStyle(color: ConstructionColors.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(
              'Garder l’entreprise',
              style: TextStyle(color: ConstructionColors.muted),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(
              'Confirmer la fermeture',
              style: TextStyle(color: ConstructionColors.red),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      final refund = await controller.closeCompany();
      if (!context.mounted) return;
      if (refund == -1) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Vendez tous les chantiers terminés avant de fermer l’entreprise.',
            ),
          ),
        );
        return;
      }
      if (refund == -2) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Horloge incohérente : rétablissez l’heure avant toute opération.',
            ),
          ),
        );
        return;
      }
      if (refund == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('L’entreprise est introuvable.')),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Entreprise fermée. ${formatConstructionLira(refund)} crédités sur le Compte Business.',
          ),
        ),
      );
      onClosed();
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Fermeture impossible : $error')));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final snapshot = controller.snapshot!;
      return ConstructionScaffold(
        title: 'Finances et fiscalité',
        trailing: IconButton(
          tooltip: 'Changer le nom',
          onPressed: () => Navigator.of(context).pushNamed('/rename'),
          icon: const Icon(Icons.edit_outlined, color: Colors.white),
        ),
        children: [
          ConstructionPanel(
            child: Column(
              children: [
                ConstructionMoneyRow(
                  label: 'Gains totaux des chantiers',
                  amount: formatConstructionLira(snapshot.totalGainsMinor),
                ),
                ConstructionMoneyRow(
                  label: 'Capitalisation',
                  amount: formatConstructionLira(snapshot.capitalizationMinor),
                  emphasized: true,
                ),
                ConstructionMoneyRow(
                  label: 'Revenu moyen par heure',
                  amount: formatConstructionLira(
                    snapshot.averageProfitPerHourMinor,
                  ),
                ),
              ],
            ),
          ),
          const ConstructionSection('Fiscalité'),
          const ConstructionPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Informations fiscales',
                  style: TextStyle(
                    color: ConstructionColors.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'La fiscalité sera calculée par le futur système central Impôts & Taxes. Aucun impôt n’est calculé dans ce module.',
                  style: TextStyle(color: ConstructionColors.muted),
                ),
                SizedBox(height: 12),
                ConstructionBlueButton(
                  label: 'Accéder aux impôts',
                  onPressed: null,
                ),
              ],
            ),
          ),
          const ConstructionSection('Entreprise'),
          ConstructionSecondaryButton(
            label: 'Changer le nom · 250,00 L',
            icon: Icons.edit_outlined,
            onPressed: () =>
                Navigator.of(context).pushNamed('/rename').then((value) {
                  if (value == true) onRenamed();
                }),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              onPressed: controller.busy ? null : () => _close(context),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Fermer l’entreprise'),
              style: OutlinedButton.styleFrom(
                foregroundColor: ConstructionColors.red,
                side: const BorderSide(color: ConstructionColors.red),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(25),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}
