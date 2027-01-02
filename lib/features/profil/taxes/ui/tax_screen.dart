import 'package:flutter/material.dart';

import '../../../../core/database/database_constants.dart';
import '../../../../core/format/money_format.dart';
import '../../ui/widgets/profil_widgets.dart';
import '../data/tax_models.dart';
import '../data/tax_repository.dart';

class TaxScreen extends StatefulWidget {
  const TaxScreen({super.key, this.repository});

  final TaxRepository? repository;

  @override
  State<TaxScreen> createState() => _TaxScreenState();
}

class _TaxScreenState extends State<TaxScreen> {
  late final TaxRepository _repository = widget.repository ?? TaxRepository();
  TaxSnapshot? _snapshot;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final snapshot = await _repository.read();
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _error = null;
      });
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'Solaris taxes screen',
        ),
      );
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _pay() async {
    final snapshot = _snapshot;
    if (snapshot == null || snapshot.outstandingMinor == BigInt.zero) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Régulariser les impôts ?'),
        content: Text(
          'Le montant dû de ${formatBigIntLira(snapshot.outstandingMinor)} '
          'sera débité du Compte courant. Le paiement sera ajouté à l’historique.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Payer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final result = await _repository.payAllDue(
        accountId: DatabaseConstants.accountChecking,
      );
      if (!mounted) return;
      final message = switch (result) {
        TaxPaymentResult.paid => 'Impôts régularisés.',
        TaxPaymentResult.nothingDue => 'Aucun impôt dû.',
        TaxPaymentResult.insufficientFunds =>
          'Solde insuffisant sur le Compte courant. Aucun montant n’a été débité.',
      };
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      await _refresh();
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'Solaris tax payment',
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Impossible d’enregistrer le paiement.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    return Scaffold(
      backgroundColor: ProfilPalette.background,
      body: SafeArea(
        child: _error != null && snapshot == null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Impossible de charger les impôts.'),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: _refresh,
                      child: const Text('Réessayer'),
                    ),
                  ],
                ),
              )
            : snapshot == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(18, 28, 18, 30),
                children: [
                  ProfilPageHeader(
                    title: 'Impôts',
                    onBack: () => Navigator.of(context).maybePop(),
                  ),
                  ProfilPanel(
                    padding: const EdgeInsets.all(16),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF3A2D08), Color(0xFF15130D)],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _amountRow('Total dû', snapshot.outstandingMinor),
                        const SizedBox(height: 8),
                        _amountRow('Déjà payé', snapshot.paidMinor),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _busy || snapshot.outstandingMinor == BigInt.zero
                        ? null
                        : _pay,
                    child: Text(
                      _busy ? 'Enregistrement…' : 'Payer / régulariser',
                    ),
                  ),
                  const ProfilSectionTitle('Détail par source'),
                  ProfilPanel(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Column(
                      children: [
                        for (final source in snapshot.sources)
                          _sourceRow(source),
                      ],
                    ),
                  ),
                  if (snapshot.periods.isNotEmpty) ...[
                    const ProfilSectionTitle('Périodes fiscales'),
                    ProfilPanel(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Column(
                        children: [
                          for (final period in snapshot.periods)
                            _periodRow(period),
                        ],
                      ),
                    ),
                  ],
                  const ProfilSectionTitle('Historique des paiements'),
                  if (snapshot.payments.isEmpty)
                    const ProfilPanel(
                      child: Text(
                        'Aucun paiement enregistré.',
                        style: TextStyle(color: ProfilPalette.muted),
                      ),
                    )
                  else
                    ProfilPanel(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Column(
                        children: [
                          for (final payment in snapshot.payments)
                            _paymentRow(payment),
                        ],
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

Widget _amountRow(String label, BigInt amount) => Row(
  children: [
    Expanded(
      child: Text(label, style: const TextStyle(color: Colors.white)),
    ),
    Text(
      formatBigIntLira(amount),
      style: const TextStyle(
        color: ProfilPalette.gold,
        fontWeight: FontWeight.w700,
      ),
    ),
  ],
);

Widget _sourceRow(TaxSourceSummary source) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 7),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(source.source.label),
            const SizedBox(height: 2),
            Text(
              'Taux ${(source.source.rateBps ~/ 100)},${(source.source.rateBps % 100).toString().padLeft(2, '0')} %',
              style: const TextStyle(color: ProfilPalette.muted, fontSize: 12),
            ),
          ],
        ),
      ),
      const SizedBox(width: 8),
      Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text('Dû ${formatBigIntLira(source.outstandingMinor)}'),
          Text(
            'Payé ${formatBigIntLira(source.paidMinor)}',
            style: const TextStyle(color: ProfilPalette.muted, fontSize: 12),
          ),
        ],
      ),
    ],
  ),
);

Widget _periodRow(TaxPeriodSummary period) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 7),
  child: Row(
    children: [
      Expanded(child: Text(period.periodKey)),
      Text(
        switch (period.status) {
          'paid' => 'Payée',
          'due' => 'À régler',
          _ => 'En cours',
        },
        style: TextStyle(
          color: period.status == 'paid'
              ? ProfilPalette.positive
              : period.status == 'due'
              ? ProfilPalette.danger
              : ProfilPalette.muted,
        ),
      ),
      const SizedBox(width: 10),
      Text(formatBigIntLira(period.outstandingMinor)),
    ],
  ),
);

Widget _paymentRow(TaxPaymentHistory payment) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 7),
  child: Row(
    children: [
      Expanded(
        child: Text(
          '${payment.periodKey} · ${DateTime.fromMillisecondsSinceEpoch(payment.createdAtMs).toLocal()}',
        ),
      ),
      Text(formatBigIntLira(payment.amountMinor)),
    ],
  ),
);
