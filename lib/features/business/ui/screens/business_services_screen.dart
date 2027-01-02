import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/transfer_screens.dart';
import '../../data/models/business_models.dart';
import '../business_controller.dart';
import '../widgets/business_widgets.dart';
import 'business_found_screen.dart';
import 'business_merge_screen.dart';
import 'business_slots_screen.dart';

/// Ouvre le parcours Dépôt / Retrait partagé avec les autres modules.
Future<void> openBusinessTransfer(
  BuildContext context,
  BusinessController controller,
  TransferDirection direction,
) {
  final before = controller.snapshot!;
  final deposit = direction == TransferDirection.deposit;
  return openTransferScreen(
    context,
    TransferScreenRequest(
      direction: direction,
      moduleName: 'Compte Business',
      moduleBalanceLabel: 'Solde Compte Business',
      checkingBalanceMinor: before.checkingBalanceMinor,
      moduleBalanceMinor: before.balanceMinor,
      colors: const TransferScreenColors(
        background: AppColors.background,
        surface: BusinessColors.surface,
        accent: BusinessColors.gold,
        muted: BusinessColors.subtle,
        error: Color(0xFFFF8A80),
        onAccent: Colors.black,
      ),
      onTransfer: (amountMinor) async {
        final done = await controller.transfer(
          deposit
              ? BusinessTransferKind.deposit
              : BusinessTransferKind.withdraw,
          amountMinor,
        );
        final after = controller.snapshot!;
        if (done == true) {
          return TransferOutcome.success(
            checkingBalanceMinor: after.checkingBalanceMinor,
            moduleBalanceMinor: after.balanceMinor,
          );
        }
        final source = deposit
            ? after.checkingBalanceMinor
            : after.balanceMinor;
        if (done == false && amountMinor > source) {
          return TransferOutcome.failure(
            TransferFailure.insufficientFunds,
            missingMinor: amountMinor - source,
          );
        }
        return const TransferOutcome.failure(TransferFailure.suspended);
      },
    ),
  );
}

class BusinessServicesScreen extends StatelessWidget {
  const BusinessServicesScreen({
    super.key,
    required this.controller,
    required this.onOpenConstruction,
    required this.onOpenBank,
  });

  final BusinessController controller;
  final VoidCallback onOpenConstruction;
  final VoidCallback onOpenBank;

  @override
  Widget build(BuildContext context) {
    void open(Widget screen) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
    return BusinessScaffold(
      title: 'Services',
      children: [
        BusinessServiceTile(
          icon: Icons.storefront_outlined,
          title: 'Emplacements commerciaux',
          subtitle: 'Acheter des emplacements',
          onTap: () => open(BusinessSlotsScreen(controller: controller)),
        ),
        BusinessServiceTile(
          icon: Icons.add_business_outlined,
          title: 'Fonder une entreprise',
          subtitle: 'Choisir une catégorie',
          onTap: () => open(
            BusinessFoundScreen(
              onOpenConstruction: onOpenConstruction,
              onOpenBank: onOpenBank,
            ),
          ),
        ),
        BusinessServiceTile(
          icon: Icons.merge_type_rounded,
          title: 'Fusion d’entreprises',
          subtitle: 'Réunir vos entreprises',
          onTap: () => open(BusinessMergeScreen(controller: controller)),
        ),
        BusinessServiceTile(
          icon: Icons.add_rounded,
          title: 'Dépôt',
          subtitle: 'Depuis le Compte Courant',
          onTap: () => openBusinessTransfer(
            context,
            controller,
            TransferDirection.deposit,
          ),
        ),
        BusinessServiceTile(
          icon: Icons.file_download_outlined,
          title: 'Retrait',
          subtitle: 'Vers le Compte Courant',
          onTap: () => openBusinessTransfer(
            context,
            controller,
            TransferDirection.withdraw,
          ),
        ),
      ],
    );
  }
}
