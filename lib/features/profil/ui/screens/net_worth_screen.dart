import 'package:flutter/material.dart';

import '../../../../core/format/money_format.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/models/profil_models.dart';
import '../../rules/net_worth_rules.dart';
import '../profil_controller.dart';
import '../widgets/profil_widgets.dart';

class NetWorthScreen extends StatelessWidget {
  const NetWorthScreen({
    super.key,
    required this.controller,
    required this.onOpenStatistics,
  });

  final ProfilController controller;
  final VoidCallback onOpenStatistics;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(title: const Text('Fortune totale')),
    body: ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final snapshot = controller.snapshot;
        if (snapshot == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final total = NetWorthRules.total(snapshot.netWorthLines);
        final grouped = <String, List<ProfilValueLine>>{};
        for (final line in snapshot.netWorthLines) {
          grouped.putIfAbsent(line.section, () => []).add(line);
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
          children: [
            for (final section in grouped.entries) ...[
              ProfilSectionTitle(section.key),
              ProfilPanel(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                child: Column(
                  children: [
                    for (final line in section.value)
                      _ValueRow(
                        label: line.label,
                        amount: line.amountMinor,
                        shareBps: NetWorthRules.shareBasisPoints(
                          amount: line.amountMinor,
                          total: total,
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            ProfilPanel(
              child: _ValueRow(
                label: 'Fortune totale',
                amount: total,
                shareBps: total > BigInt.zero ? 10000 : 0,
                emphasized: true,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onOpenStatistics,
              icon: const Icon(Icons.query_stats_rounded),
              label: const Text('Statistiques'),
            ),
          ],
        );
      },
    ),
  );
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({
    required this.label,
    required this.amount,
    required this.shareBps,
    this.emphasized = false,
  });

  final String label;
  final BigInt amount;
  final int shareBps;
  final bool emphasized;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      children: [
        Expanded(
          flex: 4,
          child: Text(
            label,
            style: TextStyle(
              color: emphasized ? Colors.white : AppColors.muted,
              fontWeight: emphasized ? FontWeight.w700 : FontWeight.normal,
            ),
          ),
        ),
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatBigIntLira(amount),
                textAlign: TextAlign.end,
                style: TextStyle(
                  color: emphasized ? AppColors.gold : Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                formatPercent(shareBps),
                style: const TextStyle(color: AppColors.muted, fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
