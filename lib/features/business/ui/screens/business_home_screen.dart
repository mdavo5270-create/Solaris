import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../business_controller.dart';
import '../widgets/business_account_card.dart';
import '../widgets/business_widgets.dart';
import 'business_services_screen.dart';

class BusinessHomeScreen extends StatelessWidget {
  const BusinessHomeScreen({super.key, required this.controller});

  final BusinessController controller;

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
                        builder: (_) =>
                            BusinessServicesScreen(controller: controller),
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
                      // Emplacements utilisés / possédés.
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
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: EdgeInsets.all(22),
                child: Center(child: BusinessEmptyState()),
              ),
            ),
          ],
        );
      },
    ),
  );
}
