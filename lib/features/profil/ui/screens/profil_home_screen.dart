import 'package:flutter/material.dart';

import '../../../../core/format/money_format.dart';
import '../../../../core/theme/app_theme.dart';
import '../../rules/net_worth_rules.dart';
import '../profil_controller.dart';
import '../widgets/profil_widgets.dart';

class ProfilHomeScreen extends StatelessWidget {
  const ProfilHomeScreen({
    super.key,
    required this.controller,
    required this.onOpenNetWorth,
    required this.onOpenStatistics,
  });

  final ProfilController controller;
  final VoidCallback onOpenNetWorth;
  final VoidCallback onOpenStatistics;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(title: const Text('Profil')),
    body: ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final snapshot = controller.snapshot;
        if (snapshot == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final total = NetWorthRules.total(snapshot.netWorthLines);
        final liquidities = NetWorthRules.liquidities(snapshot.netWorthLines);
        final assets = total - liquidities;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
          children: [
            Text(
              snapshot.playerName,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 22),
            ProfilPanel(
              onTap: onOpenNetWorth,
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Fortune totale',
                    style: TextStyle(color: AppColors.muted, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      formatBigIntLira(total),
                      style: const TextStyle(
                        color: AppColors.gold,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const Align(
                    alignment: Alignment.centerRight,
                    child: Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.gold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            ProfilPanel(
              child: Column(
                children: [
                  _SummaryRow(
                    label: 'Liquidités',
                    amount: formatBigIntLira(liquidities),
                  ),
                  const Divider(height: 24),
                  _SummaryRow(
                    label: 'Actifs',
                    amount: formatBigIntLira(assets),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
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

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.amount});

  final String label;
  final String amount;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(label, style: const TextStyle(color: AppColors.muted)),
      ),
      Text(
        amount,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}
