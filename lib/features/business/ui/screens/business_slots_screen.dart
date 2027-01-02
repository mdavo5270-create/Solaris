import 'package:flutter/material.dart';

import '../../../../core/format/money_format.dart';
import '../../data/models/business_models.dart';
import '../../rules/business_config.dart';
import '../business_controller.dart';
import '../widgets/business_widgets.dart';

class BusinessSlotsScreen extends StatelessWidget {
  const BusinessSlotsScreen({super.key, required this.controller});

  final BusinessController controller;

  static String _price(BigInt minor) =>
      minor.isValidInt ? formatLira(minor.toInt()) : 'Hors de portée';

  Future<void> _buy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final String message;
    try {
      final result = await controller.buySlot();
      if (result == null) return;
      final data = controller.snapshot!;
      message = switch (result) {
        SlotPurchaseResult.success => 'Emplacement ${data.slotsOwned} acheté.',
        SlotPurchaseResult.insufficientFunds =>
          'Solde insuffisant : il manque '
              '${_price(data.nextSlotPriceMinor - BigInt.from(data.balanceMinor))}.',
        SlotPurchaseResult.maxSlotsReached =>
          'Vous possédez déjà le maximum de 8 emplacements.',
        SlotPurchaseResult.minimumCategoriesRequired =>
          'Créez au moins une autre catégorie avant d’acheter un emplacement.',
      };
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      messenger.showSnackBar(
        const SnackBar(content: Text('Achat impossible pour le moment.')),
      );
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final data = controller.snapshot!;
      return BusinessScaffold(
        title: 'Emplacements commerciaux',
        children: [
          Text(
            'Emplacements possédés : ${data.slotsOwned}',
            style: const TextStyle(color: BusinessColors.subtle, fontSize: 14),
          ),
          const SizedBox(height: 12),
          BusinessPanel(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            child: Column(
              children: [
                const Icon(
                  Icons.storefront_outlined,
                  size: 52,
                  color: BusinessColors.gold,
                ),
                const SizedBox(height: 14),
                Text(
                  'Emplacement ${data.slotsOwned + 1}',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _price(data.nextSlotPriceMinor),
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  '30 % plus cher que le précédent',
                  style: TextStyle(color: BusinessColors.subtle, fontSize: 13),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed:
                      controller.busy ||
                          data.slotsOwned >= BusinessConfig.maxSlots
                      ? null
                      : () => _buy(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: BusinessColors.gold,
                    foregroundColor: Colors.black,
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'Acheter',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Solde Compte Business : ${formatLira(data.balanceMinor)}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: BusinessColors.subtle, fontSize: 13),
          ),
        ],
      );
    },
  );
}
