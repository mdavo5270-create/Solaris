import 'package:flutter/material.dart';

import '../../data/holding_models.dart';
import '../../rules/holding_config.dart';
import '../../rules/holding_rules.dart';
import '../holding_controller.dart';
import 'holding_widgets.dart';

class HoldingFusionsScreen extends StatelessWidget {
  const HoldingFusionsScreen({
    super.key,
    required this.controller,
    required this.onOpenHolding,
    required this.onExit,
  });

  final HoldingController controller;
  final VoidCallback onOpenHolding;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final data = controller.snapshot!;
      final conditions = HoldingRules.conditions(
        topCompanies: data.topCompanies,
        stockCashMinor: data.stockCashMinor,
        businessCashMinor: data.businessCashMinor,
        holdingExists: data.holdingExists,
      );
      final requiredStocks = HoldingRules.requiredStockCashMinor(
        data.topCompanies,
      );
      final income = HoldingRules.estimatedDividendMinorPerHour(
        data.topCompanies,
      );
      return HoldingPage(
        title: 'Société holding',
        largeTitle: true,
        onBack: onExit,
        children: [
          HoldingCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const CircleAvatar(
                      radius: 28,
                      backgroundColor: HoldingColors.violet,
                      child: Icon(
                        Icons.account_balance_rounded,
                        color: Colors.white,
                        size: 29,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Text(
                        'Société holding',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _ConditionProgress(
                  label: '40 titres marqués · HLD',
                  detail: 'Au moins 5 % des parts disponibles sur chacun',
                  valueLabel:
                      '${conditions.markedCompanies}/${HoldingConfig.topCount}',
                  progress: HoldingRules.progressRatio(
                    BigInt.from(conditions.markedCompanies),
                    BigInt.from(HoldingConfig.topCount),
                    ready: conditions.markedCompaniesReady,
                  ),
                  ready: conditions.markedCompaniesReady,
                ),
                const SizedBox(height: 18),
                _ConditionProgress(
                  label: 'Compte Bourse (acc_stocks)',
                  detail: '100 % des parts restantes + 10 % de réserve',
                  valueLabel: requiredStocks == BigInt.zero
                      ? 'Toutes les parts sont déjà détenues'
                      : '${HoldingRules.abbreviatedLira(BigInt.from(data.stockCashMinor))} / '
                            '${HoldingRules.abbreviatedLira(requiredStocks, roundUp: true)}',
                  progress: HoldingRules.progressRatio(
                    BigInt.from(data.stockCashMinor),
                    requiredStocks,
                    ready: conditions.stockCashReady,
                  ),
                  ready: conditions.stockCashReady,
                ),
                const SizedBox(height: 18),
                _ConditionProgress(
                  label: 'Compte Business (acc_business)',
                  detail: 'Solde minimum',
                  valueLabel:
                      '${HoldingRules.abbreviatedLira(BigInt.from(data.businessCashMinor))} / '
                      '${HoldingRules.abbreviatedLira(BigInt.from(HoldingConfig.businessCashRequiredMinor), roundUp: true)}',
                  progress: HoldingRules.progressRatio(
                    BigInt.from(data.businessCashMinor),
                    BigInt.from(HoldingConfig.businessCashRequiredMinor),
                    ready: conditions.businessCashReady,
                  ),
                  ready: conditions.businessCashReady,
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B2A45),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Revenu potentiel estimé\n'
                    '${HoldingRules.abbreviatedLira(income)} / heure · '
                    'indicatif, calculé selon les cours et le cycle actuel des dividendes. '
                    'Non garanti.',
                    style: const TextStyle(
                      color: HoldingColors.lightBlue,
                      height: 1.5,
                    ),
                  ),
                ),
                if (conditions.canCreate) ...[
                  const SizedBox(height: 16),
                  HoldingPrimaryButton(
                    label: 'Ouvrir',
                    onPressed: controller.busy ? null : () => _create(context),
                  ),
                ] else if (data.holdingExists) ...[
                  const SizedBox(height: 14),
                  const Text(
                    'Une Holding existe déjà : seconde création bloquée.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: HoldingColors.red),
                  ),
                  if (!data.isClosed)
                    TextButton(
                      onPressed: onOpenHolding,
                      child: const Text('Ouvrir la Holding'),
                    ),
                ],
              ],
            ),
          ),
          if (controller.error != null) ...[
            const SizedBox(height: 12),
            Text(
              'Impossible de charger les données Holding : ${controller.error}',
              style: const TextStyle(color: HoldingColors.red),
            ),
          ],
        ],
      );
    },
  );

  Future<void> _create(BuildContext context) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _HoldingNameDialog(),
    );
    if (name == null || !context.mounted) return;
    final result = await controller.create(name);
    if (!context.mounted) return;
    if (result == HoldingActionResult.success) {
      onOpenHolding();
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(_message(result))));
  }

  String _message(HoldingActionResult result) => switch (result) {
    HoldingActionResult.alreadyExists =>
      'Une Holding existe déjà : seconde création bloquée.',
    HoldingActionResult.conditionsNotMet =>
      'Les trois conditions de création ne sont pas réunies.',
    HoldingActionResult.insufficientFunds =>
      'Solde insuffisant sur le Compte Titres.',
    HoldingActionResult.noSlotAvailable =>
      'Aucun emplacement libre. Achetez un emplacement avant d’ouvrir la Holding.',
    _ => 'Création de la Holding impossible.',
  };
}

class _HoldingNameDialog extends StatefulWidget {
  const _HoldingNameDialog();

  @override
  State<_HoldingNameDialog> createState() => _HoldingNameDialogState();
}

class _HoldingNameDialogState extends State<_HoldingNameDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: HoldingColors.card,
    title: const Text(
      'Nom de la société',
      style: TextStyle(color: Colors.white),
    ),
    content: Form(
      key: _formKey,
      child: TextFormField(
        controller: _name,
        maxLength: 40,
        textCapitalization: TextCapitalization.words,
        style: const TextStyle(color: Colors.white),
        decoration: const InputDecoration(
          hintText: 'Saisir le nom de la Holding',
          hintStyle: TextStyle(color: HoldingColors.muted),
        ),
        validator: (value) {
          final normalized = value?.trim() ?? '';
          if (normalized.isEmpty) return 'Le nom est obligatoire.';
          if (normalized.length > 40) return '40 caractères maximum.';
          return null;
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: () {
          if (!_formKey.currentState!.validate()) return;
          Navigator.of(context).pop(_name.text.trim());
        },
        child: const Text('Valider'),
      ),
    ],
  );
}

class _ConditionProgress extends StatelessWidget {
  const _ConditionProgress({
    required this.label,
    required this.detail,
    required this.progress,
    required this.ready,
    this.valueLabel,
  });

  final String label;
  final String detail;
  final double progress;
  final bool ready;
  final String? valueLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(detail, style: const TextStyle(color: HoldingColors.muted)),
              const SizedBox(height: 3),
              Text(
                valueLabel ?? '',
                style: const TextStyle(
                  color: HoldingColors.muted,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  backgroundColor: const Color(0xFF34343E),
                  color: HoldingColors.lightBlue,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(
              color: ready ? HoldingColors.lightBlue : const Color(0xFF6E7286),
              width: 2,
            ),
            borderRadius: BorderRadius.circular(6),
          ),
          child: ready
              ? const Icon(
                  Icons.check_rounded,
                  size: 19,
                  color: HoldingColors.lightBlue,
                )
              : null,
        ),
      ],
    );
  }
}
