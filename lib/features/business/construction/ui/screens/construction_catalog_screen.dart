import 'package:flutter/material.dart';

import '../../data/models/construction_models.dart';
import '../../rules/construction_rules.dart';
import '../construction_controller.dart';
import '../construction_format.dart';
import '../construction_result_message.dart';
import '../widgets/construction_widgets.dart';

class ConstructionCatalogScreen extends StatelessWidget {
  const ConstructionCatalogScreen({super.key, required this.controller});

  final ConstructionController controller;

  Future<void> _confirmStart(
    BuildContext context,
    ConstructionBuilding building,
  ) async {
    final accepted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ConstructionColors.background,
      builder: (context) => _StartJobSheet(building: building),
    );
    if (accepted != true || !context.mounted) return;
    try {
      final result = await controller.startJob(building.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result == ConstructionOperationResult.success
                ? 'Chantier lancé.'
                : constructionResultMessage(result),
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Lancement impossible : $error')));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final snapshot = controller.snapshot!;
      return ConstructionScaffold(
        title: 'Nouvelle construction',
        children: [
          const Text(
            'Stock de ressources disponible',
            style: TextStyle(color: ConstructionColors.muted),
          ),
          const SizedBox(height: 10),
          ConstructionPanel(
            child: Wrap(
              spacing: 18,
              runSpacing: 10,
              children: [
                for (final resource in ConstructionResource.values)
                  Text(
                    '${resource.label}: ${snapshot.resourceQuantity(resource)} ${resource.unit}',
                    style: const TextStyle(color: Colors.white),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          for (final building in controller.catalog.buildings) ...[
            _BuildingCard(
              building: building,
              snapshot: snapshot,
              busy: controller.busy,
              onStart: () => _confirmStart(context, building),
            ),
            const SizedBox(height: 12),
          ],
        ],
      );
    },
  );
}

class _BuildingCard extends StatelessWidget {
  const _BuildingCard({
    required this.building,
    required this.snapshot,
    required this.busy,
    required this.onStart,
  });

  final ConstructionBuilding building;
  final ConstructionSnapshot snapshot;
  final bool busy;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final unlocked = ConstructionRules.isUnlocked(
      building: building,
      deliveredJobs: snapshot.deliveredJobs,
      capitalizationMinor: snapshot.capitalizationMinor,
    );
    return ConstructionPanel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.apartment_rounded,
                color: ConstructionColors.gold,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  building.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _StatusBadge(
                label: unlocked ? 'Débloqué' : 'Verrouillé',
                color: unlocked
                    ? ConstructionColors.green
                    : ConstructionColors.red,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${building.durationHours} h · Profit ${formatConstructionMajor(building.profitLira)}',
            style: const TextStyle(color: ConstructionColors.muted),
          ),
          ConstructionMoneyRow(
            label: 'Vente estimée',
            amount: formatConstructionMajor(building.salePriceLira),
          ),
          if (!unlocked)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Déblocage : ${building.unlockDelivered} chantiers livrés et capitalisation de ${formatConstructionMajor(building.unlockCapitalizationLira)}.',
                style: const TextStyle(
                  color: ConstructionColors.muted,
                  fontSize: 12,
                ),
              ),
            ),
          ConstructionPrimaryButton(
            label: unlocked
                ? 'Démarrer la construction'
                : 'Bâtiment verrouillé',
            icon: unlocked ? Icons.construction_rounded : Icons.lock_outline,
            busy: busy,
            onPressed: unlocked ? onStart : null,
          ),
        ],
      ),
    );
  }
}

class _StartJobSheet extends StatelessWidget {
  const _StartJobSheet({required this.building});

  final ConstructionBuilding building;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        22,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Lancer ${building.name} ?',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Durée estimée : ${building.durationHours} h',
              style: const TextStyle(color: ConstructionColors.muted),
            ),
            const ConstructionSection('Ressources consommées'),
            for (final resource in ConstructionResource.values)
              ConstructionMoneyRow(
                label: resource.label,
                amount: '${building.quantityFor(resource)} ${resource.unit}',
              ),
            const SizedBox(height: 6),
            const Text(
              'Les ressources sont déjà payées lors du réapprovisionnement.',
              style: TextStyle(color: ConstructionColors.muted, fontSize: 12),
            ),
            const ConstructionSection('Frais débités du Compte Business'),
            ConstructionMoneyRow(
              label: 'Frais de chantier',
              amount: formatConstructionMajor(building.siteFeesLira),
              emphasized: true,
            ),
            ConstructionMoneyRow(
              label: 'Coût total du chantier',
              amount: formatConstructionMajor(building.totalCostLira),
            ),
            ConstructionMoneyRow(
              label: 'Prix de vente',
              amount: formatConstructionMajor(building.salePriceLira),
            ),
            ConstructionMoneyRow(
              label: 'Profit net',
              amount: formatConstructionMajor(building.profitLira),
              emphasized: true,
            ),
            const SizedBox(height: 12),
            ConstructionPrimaryButton(
              label: 'Confirmer le lancement',
              icon: Icons.check_rounded,
              onPressed: () => Navigator.of(context).pop(true),
            ),
            const SizedBox(height: 8),
            ConstructionSecondaryButton(
              label: 'Annuler',
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ],
        ),
      ),
    ),
  );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: .4)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}
