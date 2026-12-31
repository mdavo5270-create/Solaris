import 'package:flutter/material.dart';

import '../../rules/business_config.dart';
import '../../rules/business_rules.dart';
import '../../holding/ui/holding_module.dart';
import '../business_controller.dart';
import '../widgets/business_widgets.dart';

class BusinessMergeScreen extends StatelessWidget {
  const BusinessMergeScreen({super.key, required this.controller});

  final BusinessController controller;

  @override
  Widget build(BuildContext context) {
    final owned = controller.snapshot!.companies
        .map((company) => company.category)
        .toSet();
    return BusinessScaffold(
      title: 'Fusion d’entreprises',
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: BusinessPanel(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.account_balance_rounded,
                      color: Color(0xFF7B3F8C),
                      size: 28,
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Société holding',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () async {
                    await Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => const HoldingModule(),
                      ),
                    );
                    if (!context.mounted) return;
                    await controller.refresh();
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF2160D8),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(44),
                  ),
                  child: const Text('Voir les conditions de création'),
                ),
              ],
            ),
          ),
        ),
        for (final merge in BusinessConfig.merges)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: BusinessPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    merge.name,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Vous devez posséder : '
                    '${merge.requires.map((c) => c.label).join(' + ')}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: BusinessColors.subtle,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: BusinessRules.canMerge(merge, owned)
                        ? () => ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Bientôt disponible')),
                          )
                        : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: BusinessColors.gold,
                      foregroundColor: Colors.black,
                      disabledBackgroundColor: const Color(0xFF24262A),
                      disabledForegroundColor: const Color(0xFFA0A0A5),
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Fusionner'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
