import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../rules/business_config.dart';
import '../business_controller.dart';
import '../widgets/business_account_card.dart';
import '../widgets/business_widgets.dart';
import 'business_services_screen.dart';

class BusinessHomeScreen extends StatelessWidget {
  const BusinessHomeScreen({
    super.key,
    required this.controller,
    required this.onOpenConstruction,
    required this.onOpenBank,
    required this.onOpenHolding,
    required this.onOpenFounder,
  });

  final BusinessController controller;
  final VoidCallback onOpenConstruction;
  final VoidCallback onOpenBank;
  final VoidCallback onOpenHolding;
  final VoidCallback onOpenFounder;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final data = controller.snapshot!;
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 0),
              sliver: SliverList.list(
                children: [
                  const Text(
                    'Business',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22),
                  ),
                  const SizedBox(height: 20),
                  BusinessAccountCard(
                    snapshot: data,
                    onServices: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => BusinessServicesScreen(
                          controller: controller,
                          onOpenConstruction: onOpenConstruction,
                          onOpenBank: onOpenBank,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Mes entreprises',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        'Emplacements ${data.slotsUsed} / ${data.slotsOwned}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: BusinessColors.gold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 32),
              sliver: SliverList.list(
                children: [
                  if (data.companies.isEmpty) ...[
                    const SizedBox(height: 42),
                    const BusinessEmptyState(),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: onOpenFounder,
                      icon: const Icon(Icons.add_business_outlined),
                      label: const Text('Fonder une entreprise'),
                    ),
                  ] else ...[
                    for (final company in data.companies)
                      BusinessServiceTile(
                        icon:
                            company.category == BusinessCategory.holding ||
                                company.category == BusinessCategory.banque
                            ? Icons.account_balance_rounded
                            : Icons.apartment_rounded,
                        iconColor: company.category == BusinessCategory.holding
                            ? const Color(0xFF7B3F8C)
                            : BusinessColors.gold,
                        title: company.displayName,
                        subtitle: switch (company.category) {
                          BusinessCategory.holding => 'Ouvrir la Holding',
                          BusinessCategory.construction =>
                            'Ouvrir Construction',
                          BusinessCategory.banque => 'Ouvrir la Banque',
                          _ => 'Ouvrir l’entreprise',
                        },
                        onTap: switch (company.category) {
                          BusinessCategory.holding => onOpenHolding,
                          BusinessCategory.construction => onOpenConstruction,
                          BusinessCategory.banque => onOpenBank,
                          _ => () => ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Bientôt disponible')),
                          ),
                        },
                      ),
                    if (data.slotsFree > 0)
                      TextButton.icon(
                        onPressed: onOpenFounder,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Fonder une entreprise'),
                      ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}
