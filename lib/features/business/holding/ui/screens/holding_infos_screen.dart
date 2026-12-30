import 'package:flutter/material.dart';

import '../../data/holding_models.dart';
import '../../rules/holding_rules.dart';
import '../holding_controller.dart';
import 'holding_widgets.dart';

class HoldingInfosScreen extends StatelessWidget {
  const HoldingInfosScreen({
    super.key,
    required this.controller,
    required this.onOpenRename,
  });

  final HoldingController controller;
  final VoidCallback onOpenRename;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final data = controller.snapshot!;
      final estimate = HoldingRules.estimatedDividendMinorPerHour(
        data.topCompanies,
      );
      final value = data.currentPortfolioValueMinor;
      return HoldingPage(
        title: data.name ?? 'Société holding',
        roundedHeader: true,
        trailing: IconButton(
          tooltip: 'Modifier le nom',
          onPressed: onOpenRename,
          icon: const Icon(Icons.edit_rounded),
          color: HoldingColors.lightBlue,
        ),
        children: [
          HoldingCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Metric(
                  label: 'Gains totaux',
                  value: HoldingRules.exactLira(data.actualNetIncomeMinor),
                ),
                _Metric(
                  label: 'Capitalisation',
                  value: HoldingRules.exactLira(value),
                ),
                _Metric(
                  label: 'Dividendes estimés · non garantis',
                  value: '${HoldingRules.exactLira(estimate)} / heure',
                ),
                const SizedBox(height: 14),
                const Text(
                  'Informations fiscales',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  'Bientôt disponible',
                  style: TextStyle(color: HoldingColors.muted),
                ),
                const SizedBox(height: 10),
                const HoldingPrimaryButton(
                  label: 'Accéder aux impôts',
                  onPressed: null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          HoldingCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'À la clôture, les positions scellées seront restituées et '
                  '30 % de leur valeur courante seront versés au Compte Business.',
                  style: TextStyle(color: HoldingColors.muted, height: 1.5),
                ),
                const SizedBox(height: 12),
                HoldingPrimaryButton(
                  label:
                      'Fermer la Holding · '
                      '${HoldingRules.abbreviatedLira(HoldingRules.closureRefundMinor(value))}',
                  icon: Icons.close_rounded,
                  onPressed: controller.busy
                      ? null
                      : () => _confirmClose(context),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );

  Future<void> _confirmClose(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: HoldingColors.card,
        title: const Text(
          'Fermer la Holding ?',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Les positions seront descellées et rendues à votre portefeuille. '
          'Cette opération est définitive et bloque une nouvelle création.',
          style: TextStyle(color: HoldingColors.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirmer la clôture'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final result = await controller.close();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result == HoldingActionResult.success
              ? 'Holding clôturée. Les titres sont descellés.'
              : 'La clôture de la Holding a échoué.',
        ),
      ),
    );
    if (result == HoldingActionResult.success) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: HoldingColors.muted),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}
