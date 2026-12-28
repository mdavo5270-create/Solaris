import 'package:flutter/material.dart';

import '../../data/models/construction_models.dart';
import '../construction_controller.dart';
import '../construction_format.dart';
import '../construction_result_message.dart';
import '../widgets/construction_widgets.dart';

class ConstructionSalesScreen extends StatelessWidget {
  const ConstructionSalesScreen({super.key, required this.controller});

  final ConstructionController controller;

  Future<void> _sell(BuildContext context, ConstructionJob job) async {
    try {
      final result = await controller.sellJob(job.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result == ConstructionOperationResult.success
                ? 'Vente réalisée : ${formatConstructionLira(job.saleMinor)} crédités sur le Compte Business.'
                : constructionResultMessage(result),
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Vente impossible : $error')));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final snapshot = controller.snapshot!;
      final jobs = snapshot.jobsReady;
      return ConstructionScaffold(
        title: 'Prêt à vendre',
        children: [
          const Text(
            'Constructions terminées',
            style: TextStyle(color: ConstructionColors.muted),
          ),
          const SizedBox(height: 16),
          if (jobs.isEmpty)
            const ConstructionPanel(
              child: Text(
                'Aucun bâtiment prêt à vendre pour le moment.',
                style: TextStyle(color: ConstructionColors.muted),
              ),
            )
          else
            for (final job in jobs) ...[
              ConstructionPanel(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      height: 130,
                      decoration: BoxDecoration(
                        color: const Color(0xFF212630),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.apartment_rounded,
                        size: 58,
                        color: ConstructionColors.gold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      job.building.name,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    ConstructionMoneyRow(
                      label: 'Prix de vente',
                      amount: formatConstructionLira(job.saleMinor),
                      emphasized: true,
                    ),
                    ConstructionPrimaryButton(
                      label: 'Vendre',
                      icon: Icons.sell_outlined,
                      busy: controller.busy,
                      onPressed: () => _sell(context, job),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
        ],
      );
    },
  );
}
