import 'package:flutter/material.dart';

import '../../../../../core/widgets/transfer_screens.dart';
import '../../application/immobilier_controller.dart';
import '../../contracts/immo_models.dart';
import '../immo_theme.dart';
import 'my_properties_screen.dart';

Future<void> openImmoTransfer(
  BuildContext context,
  ImmobilierController controller,
  TransferDirection direction,
) {
  final snapshot = controller.snapshot!;
  return openTransferScreen(
    context,
    TransferScreenRequest(
      direction: direction,
      moduleName: 'Compte immobilier',
      moduleBalanceLabel: 'Solde Compte immobilier',
      checkingBalanceMinor: snapshot.checkingBalanceMinor,
      moduleBalanceMinor: snapshot.balanceMinor,
      colors: const TransferScreenColors(
        background: ImmoColors.background,
        surface: ImmoColors.card,
        accent: ImmoColors.gold,
        muted: ImmoColors.muted,
        error: Color(0xFFFF8A80),
        onAccent: Colors.black,
      ),
      onTransfer: (amountMinor) async {
        final result = direction == TransferDirection.deposit
            ? await controller.deposit(amountMinor)
            : await controller.withdraw(amountMinor);
        if (result == ImmoResult.done) {
          final updated = controller.snapshot!;
          return TransferOutcome.success(
            checkingBalanceMinor: updated.checkingBalanceMinor,
            moduleBalanceMinor: updated.balanceMinor,
          );
        }
        if (result == ImmoResult.invalidAmount) {
          return const TransferOutcome.failure(TransferFailure.invalidAmount);
        }
        if (result == ImmoResult.insufficientFunds ||
            result == ImmoResult.insufficientCheckingFunds) {
          final sourceBalance = direction == TransferDirection.deposit
              ? snapshot.checkingBalanceMinor
              : snapshot.balanceMinor;
          return TransferOutcome.failure(
            TransferFailure.insufficientFunds,
            missingMinor: amountMinor > sourceBalance
                ? amountMinor - sourceBalance
                : 0,
          );
        }
        return const TransferOutcome.failure(TransferFailure.suspended);
      },
      secondaryActionLabel: 'Voir mes biens',
      secondaryScreenBuilder: (_) => MyPropertiesScreen(controller: controller),
    ),
  );
}
