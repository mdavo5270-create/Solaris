import 'package:flutter/material.dart';

import '../../rules/business_config.dart';
import '../../rules/business_rules.dart';
import '../business_controller.dart';
import '../widgets/business_widgets.dart';

class BusinessMergeScreen extends StatelessWidget {
  const BusinessMergeScreen({super.key, required this.controller});

  final BusinessController controller;

  @override
  Widget build(BuildContext context) {
    final owned = controller.snapshot!.companies.toSet();
    return BusinessScaffold(
      title: 'Fusion d’entreprises',
      children: [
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
