import 'package:flutter/material.dart';

import '../../../../core/format/money_format.dart';
import '../../data/models/profil_models.dart';
import '../profil_controller.dart';
import '../widgets/profil_widgets.dart';

class StatisticsScreen extends StatelessWidget {
  const StatisticsScreen({super.key, required this.controller});

  final ProfilController controller;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ProfilPalette.background,
    body: ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final snapshot = controller.snapshot;
        if (snapshot == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 28, 18, 30),
            children: [
              ProfilPageHeader(
                title: 'Statistiques',
                onBack: () => Navigator.of(context).maybePop(),
              ),
              for (final (group, title) in [
                (ProfilStatisticGroup.possessions, 'Possessions'),
                (ProfilStatisticGroup.vehicles, 'Véhicules'),
                (ProfilStatisticGroup.collections, 'Collections'),
              ]) ...[
                ProfilSectionTitle(title),
                ProfilPanel(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  child: Column(
                    children: [
                      for (final statistic in snapshot.statistics)
                        if (statistic.group == group)
                          _StatisticRow(statistic: statistic),
                    ],
                  ),
                ),
              ],
              const ProfilSectionTitle('Impôts'),
              ProfilPanel(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    _TaxRow(
                      label: 'Impôts à payer',
                      amountMinor: snapshot.taxesDueMinor,
                    ),
                    _TaxRow(
                      label: 'Impôts déjà payés',
                      amountMinor: snapshot.taxesPaidMinor,
                    ),
                  ],
                ),
              ),
              const ProfilSectionTitle('Gains depuis le début'),
              ProfilPanel(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF123B38), Color(0xFF151A3A)],
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    for (final gain in snapshot.gains) _GainRow(gain: gain),
                    const Divider(height: 20, color: ProfilPalette.outline),
                    _GainRow(
                      gain: ProfilGain(
                        label: 'Total des gains',
                        amountMinor: snapshot.totalGainsMinor,
                      ),
                      emphasized: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _TaxRow extends StatelessWidget {
  const _TaxRow({required this.label, required this.amountMinor});

  final String label;
  final BigInt amountMinor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: const TextStyle(color: Colors.white)),
        ),
        Text(
          formatBigIntLira(amountMinor),
          style: const TextStyle(
            color: ProfilPalette.gold,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _StatisticRow extends StatelessWidget {
  const _StatisticRow({required this.statistic});

  final ProfilStatistic statistic;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                statistic.label,
                style: const TextStyle(color: Colors.white),
              ),
              if (statistic.completionLabel != null)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    statistic.completionLabel!,
                    style: const TextStyle(
                      color: ProfilPalette.gold,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          statistic.showTotal
              ? '${statistic.owned} / ${statistic.total}'
              : '${statistic.owned}',
          style: const TextStyle(
            color: ProfilPalette.muted,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _GainRow extends StatelessWidget {
  const _GainRow({required this.gain, this.emphasized = false});

  final ProfilGain gain;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final color = emphasized
        ? ProfilPalette.gold
        : gain.amountMinor > BigInt.zero
        ? ProfilPalette.positive
        : gain.amountMinor < BigInt.zero
        ? ProfilPalette.danger
        : Colors.white;
    final amount = formatBigIntLira(
      gain.amountMinor,
    ).replaceFirst(' Lira', ' ${gain.currencySymbol}');
    final signedAmount = gain.amountMinor > BigInt.zero ? '+ $amount' : amount;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  gain.label,
                  style: TextStyle(
                    color: emphasized ? Colors.white : ProfilPalette.muted,
                    fontWeight: emphasized ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
                if (gain.note != null)
                  Text(
                    gain.note!,
                    style: const TextStyle(
                      color: ProfilPalette.gold,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            signedAmount,
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
