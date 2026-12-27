import 'package:flutter/material.dart';

import '../../../../core/format/money_format.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/models/profil_models.dart';
import '../profil_controller.dart';
import '../widgets/profil_widgets.dart';

class StatisticsScreen extends StatelessWidget {
  const StatisticsScreen({super.key, required this.controller});

  final ProfilController controller;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(title: const Text('Statistiques')),
    body: ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final snapshot = controller.snapshot;
        if (snapshot == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
          children: [
            const ProfilSectionTitle('Possessions'),
            ProfilPanel(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                children: [
                  for (final statistic in snapshot.statistics)
                    _StatisticRow(statistic: statistic),
                ],
              ),
            ),
            const ProfilSectionTitle('Gains cumulés depuis le début'),
            ProfilPanel(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                children: [
                  for (final gain in snapshot.gains) _GainRow(gain: gain),
                  const Divider(height: 20),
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
        );
      },
    ),
  );
}

class _StatisticRow extends StatelessWidget {
  const _StatisticRow({required this.statistic});

  final ProfilStatistic statistic;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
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
                    style: const TextStyle(color: AppColors.gold, fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
        Text(
          statistic.showTotal
              ? '${statistic.owned} / ${statistic.total}'
              : '${statistic.owned}',
          style: const TextStyle(
            color: AppColors.muted,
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
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                gain.label,
                style: TextStyle(
                  color: emphasized ? Colors.white : AppColors.muted,
                  fontWeight: emphasized ? FontWeight.w700 : FontWeight.normal,
                ),
              ),
              if (gain.note != null)
                Text(
                  gain.note!,
                  style: const TextStyle(color: AppColors.gold, fontSize: 12),
                ),
            ],
          ),
        ),
        Text(
          formatBigIntLira(
            gain.amountMinor,
          ).replaceFirst(' Lira', ' ${gain.currencySymbol}'),
          style: TextStyle(
            color: emphasized ? AppColors.gold : Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}
