import 'package:flutter/material.dart';

import '../../../../core/format/money_format.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/models/patrimoine_models.dart';
import '../../rules/patrimoine_rules.dart';
import '../patrimoine_controller.dart';
import 'patrimoine_widgets.dart';

int discountPercent(PatrimoineKind kind) =>
    PatrimoineRules.resaleDiscountBps(kind) ~/ 100;

Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String action,
  required List<Widget> lines,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      backgroundColor: AppColors.elevated,
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: lines),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialog).pop(false),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialog).pop(true),
          child: Text(action),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

Future<void> _report(
  BuildContext context, {
  required bool success,
  required String title,
  required String message,
}) => showDialog<void>(
  context: context,
  builder: (dialog) => AlertDialog(
    backgroundColor: AppColors.elevated,
    icon: Icon(
      success ? Icons.check_circle_rounded : Icons.error_outline_rounded,
      size: 44,
      color: success ? AppColors.positive : AppColors.negative,
    ),
    title: Text(title, textAlign: TextAlign.center),
    content: Text(message, textAlign: TextAlign.center),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(dialog).pop(),
        child: const Text('Fermer'),
      ),
    ],
  ),
);

Future<void> buyFlow(
  BuildContext context,
  PatrimoineController controller,
  CatalogItem item,
) async {
  final confirmed = await _confirm(
    context,
    title: 'Confirmer l’achat',
    action: 'Confirmer',
    lines: [
      Text(item.name),
      const SizedBox(height: 12),
      FigureRow('Prix', formatLira(item.priceCents)),
      FigureRow('Débité de', 'Compte courant'),
    ],
  );
  if (!confirmed || !context.mounted) return;
  try {
    final result = await controller.buy(item);
    if (result == null || !context.mounted) return;
    await _report(
      context,
      success: result == PurchaseResult.success,
      title: switch (result) {
        PurchaseResult.success => 'Achat réussi',
        PurchaseResult.insufficientFunds => 'Solde insuffisant',
        PurchaseResult.alreadyOwned => 'Déjà possédé',
      },
      message: switch (result) {
        PurchaseResult.success => '${item.name} rejoint votre patrimoine.',
        PurchaseResult.insufficientFunds =>
          'Alimentez votre Compte courant pour acheter ce bien.',
        PurchaseResult.alreadyOwned =>
          'Cet objet de collection n’existe qu’en un seul exemplaire.',
      },
    );
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack),
    );
    if (!context.mounted) return;
    await _report(
      context,
      success: false,
      title: 'Achat impossible',
      message: 'L’opération n’a pas abouti. Réessayez.',
    );
  }
}

Future<void> sellFlow(
  BuildContext context,
  PatrimoineController controller,
  OwnedItem owned,
) async {
  final name = controller.item(owned.itemId)?.name ?? owned.itemId;
  final kind = owned.category.kind;
  final credit = PatrimoineRules.resaleValueCents(
    owned.purchasePriceCents,
    kind,
  );
  final confirmed = await _confirm(
    context,
    title: 'Confirmer la revente',
    action: 'Confirmer la revente',
    lines: [
      Text(name),
      const SizedBox(height: 12),
      FigureRow('Prix payé', formatLira(owned.purchasePriceCents)),
      FigureRow(
        'Décote (${discountPercent(kind)} %)',
        formatLira(credit - owned.purchasePriceCents),
        color: AppColors.negative,
      ),
      FigureRow(
        'Montant crédité',
        formatLira(credit),
        color: AppColors.positive,
      ),
    ],
  );
  if (!confirmed || !context.mounted) return;
  try {
    final result = await controller.sell(owned);
    if (result == null || !context.mounted) return;
    await _report(
      context,
      success: result == SaleResult.success,
      title: result == SaleResult.success ? 'Revente réussie' : 'Déjà revendu',
      message: result == SaleResult.success
          ? '${formatLira(credit)} crédités sur votre Compte courant.'
          : 'Ce bien ne figure plus dans votre patrimoine.',
    );
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack),
    );
    if (!context.mounted) return;
    await _report(
      context,
      success: false,
      title: 'Revente impossible',
      message: 'L’opération n’a pas abouti. Réessayez.',
    );
  }
}
