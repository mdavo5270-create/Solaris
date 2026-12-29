import 'package:flutter/material.dart';

import '../../data/models/construction_models.dart';
import '../construction_controller.dart';
import '../construction_format.dart';
import '../widgets/construction_widgets.dart';

class ConstructionDashboardScreen extends StatelessWidget {
  const ConstructionDashboardScreen({
    super.key,
    required this.controller,
    required this.onProjects,
    required this.onSales,
    required this.onResources,
    required this.onCatalog,
    required this.onFinances,
    this.onExit,
  });

  final ConstructionController controller;
  final VoidCallback onProjects;
  final VoidCallback onSales;
  final VoidCallback onResources;
  final VoidCallback onCatalog;
  final VoidCallback onFinances;
  final VoidCallback? onExit;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final snapshot = controller.snapshot!;
      final buildingValue = _sum(snapshot.jobsBuilding, (job) => job.saleMinor);
      final readyValue = _sum(snapshot.jobsReady, (job) => job.saleMinor);
      return ConstructionScaffold(
        title: snapshot.company!.name,
        onBack: onExit,
        trailing: IconButton(
          tooltip: 'Finances et fiscalité',
          onPressed: onFinances,
          icon: const Icon(Icons.settings_rounded, color: Colors.white),
        ),
        children: [
          const Text(
            'Société de construction',
            style: TextStyle(color: ConstructionColors.muted),
          ),
          const ConstructionSection('Vue d’ensemble'),
          Row(
            children: [
              Expanded(
                child: _SummaryCard(
                  title: 'En construction',
                  amount: formatConstructionLira(buildingValue),
                  count: snapshot.jobsBuilding.length,
                  icon: Icons.construction_rounded,
                  onTap: onProjects,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SummaryCard(
                  title: 'Prêt à vendre',
                  amount: formatConstructionLira(readyValue),
                  count: snapshot.jobsReady.length,
                  icon: Icons.sell_outlined,
                  onTap: onSales,
                ),
              ),
            ],
          ),
          ConstructionSection(
            'Liste des projets',
            trailing: TextButton(
              onPressed: onProjects,
              child: const Text(
                'Voir ›',
                style: TextStyle(color: ConstructionColors.red),
              ),
            ),
          ),
          ConstructionPanel(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: snapshot.jobsInProgress.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Aucun projet en cours',
                      style: TextStyle(color: ConstructionColors.muted),
                    ),
                  )
                : Column(
                    children: [
                      for (final job in snapshot.jobsInProgress.take(3))
                        _ProjectLine(job: job, nowMs: snapshot.nowMs),
                    ],
                  ),
          ),
          ConstructionSection('Ressources'),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: ConstructionResource.values.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 2.5,
            ),
            itemBuilder: (context, index) {
              final resource = ConstructionResource.values[index];
              return ConstructionPanel(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Icon(
                      constructionResourceIcon(resource),
                      color: ConstructionColors.gold,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            resource.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: ConstructionColors.muted,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            '${snapshot.resourceQuantity(resource)} ${resource.unit}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: ConstructionColors.text,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 18),
          ConstructionSecondaryButton(
            label: 'Réapprovisionner les ressources',
            icon: Icons.inventory_2_outlined,
            onPressed: onResources,
          ),
          const SizedBox(height: 10),
          ConstructionPrimaryButton(
            label: 'Démarrer une nouvelle construction',
            icon: Icons.add_rounded,
            onPressed: onCatalog,
          ),
        ],
      );
    },
  );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.title,
    required this.amount,
    required this.count,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String amount;
  final int count;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ConstructionPanel(
    onTap: onTap,
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: ConstructionColors.red, size: 22),
        const SizedBox(height: 12),
        Text(title, style: const TextStyle(color: ConstructionColors.muted)),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            amount,
            style: const TextStyle(
              color: ConstructionColors.text,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '$count ${count == 1 ? 'projet' : 'projets'}',
          style: const TextStyle(color: ConstructionColors.muted, fontSize: 12),
        ),
      ],
    ),
  );
}

class _ProjectLine extends StatelessWidget {
  const _ProjectLine({required this.job, required this.nowMs});

  final ConstructionJob job;
  final int nowMs;

  @override
  Widget build(BuildContext context) {
    final ready = job.isReadyAt(nowMs);
    final remaining = job.endsAtMs - nowMs;
    final hours = remaining ~/ Duration.millisecondsPerHour;
    final minutes =
        remaining %
        Duration.millisecondsPerHour ~/
        Duration.millisecondsPerMinute;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          const Icon(Icons.apartment_rounded, color: ConstructionColors.red),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(job.building.name),
                Text(
                  ready ? 'Prêt à vendre' : '⏱ $hours h $minutes min',
                  style: const TextStyle(
                    color: ConstructionColors.muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Text(
            formatConstructionLira(job.saleMinor),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

int _sum(Iterable<ConstructionJob> jobs, int Function(ConstructionJob) value) {
  final result = jobs.fold<BigInt>(
    BigInt.zero,
    (sum, job) => sum + BigInt.from(value(job)),
  );
  if (!result.isValidInt) {
    throw StateError('Montant des chantiers hors limites.');
  }
  return result.toInt();
}
