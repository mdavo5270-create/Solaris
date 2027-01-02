import 'package:flutter/material.dart';

import '../../rules/business_config.dart';
import '../widgets/business_widgets.dart';

class BusinessFoundScreen extends StatelessWidget {
  const BusinessFoundScreen({
    super.key,
    required this.onOpenConstruction,
    required this.onOpenBank,
  });

  final VoidCallback onOpenConstruction;
  final VoidCallback onOpenBank;

  @override
  Widget build(BuildContext context) {
    final categories = BusinessCategory.values
        .where((category) => category != BusinessCategory.holding)
        .toList(growable: false);
    return BusinessScaffold(
      title: 'Fonder une entreprise',
      children: [
        const Text(
          'Choisissez une nouvelle catégorie d’entreprise',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: 112,
          ),
          itemCount: categories.length,
          itemBuilder: (context, index) {
            final category = categories[index];
            return BusinessPanel(
              padding: const EdgeInsets.all(8),
              onTap: category == BusinessCategory.construction
                  ? onOpenConstruction
                  : category == BusinessCategory.banque
                  ? onOpenBank
                  : () => ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        const SnackBar(content: Text('Bientôt disponible')),
                      ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.work_outline_rounded,
                    size: 30,
                    color: BusinessColors.gold,
                  ),
                  const SizedBox(height: 10),
                  Text(category.label, style: const TextStyle(fontSize: 15)),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
