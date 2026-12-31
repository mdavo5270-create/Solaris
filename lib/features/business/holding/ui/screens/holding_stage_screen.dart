import 'package:flutter/material.dart';

import '../../data/holding_models.dart';
import '../../rules/holding_config.dart';
import '../../rules/holding_rules.dart';
import '../holding_controller.dart';
import 'holding_widgets.dart';

class HoldingStageScreen extends StatelessWidget {
  const HoldingStageScreen({
    super.key,
    required this.controller,
    required this.previewStage,
    required this.onOpenStage,
    required this.onOpenInfos,
  });

  final HoldingController controller;
  final int previewStage;
  final ValueChanged<int> onOpenStage;
  final VoidCallback onOpenInfos;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final data = controller.snapshot!;
      final info = stageInfo(previewStage);
      final actual = previewStage == data.currentStage;
      final stageRemaining = _remainingMs(data, previewStage);
      return HoldingPage(
        title: data.name ?? 'Société holding',
        roundedHeader: true,
        trailing: IconButton(
          tooltip: 'Informations',
          onPressed: onOpenInfos,
          icon: const Icon(Icons.settings_rounded, color: Colors.white),
        ),
        children: [
          Container(
            height: 150,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(
                colors: [Color(0xFF26212D), Color(0xFF17171C)],
              ),
            ),
            child: const Icon(
              Icons.account_balance_rounded,
              size: 65,
              color: HoldingColors.violet,
            ),
          ),
          const SizedBox(height: 14),
          HoldingCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  actual
                      ? 'Palier $previewStage'
                      : 'Aperçu du palier $previewStage',
                  style: const TextStyle(color: HoldingColors.lightBlue),
                ),
                const SizedBox(height: 4),
                Text(
                  info.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  info.description,
                  style: const TextStyle(
                    color: HoldingColors.muted,
                    height: 1.5,
                  ),
                ),
                if (previewStage == 5 && actual) ...[
                  const SizedBox(height: 7),
                  const Text(
                    'L’une des plus grandes sociétés holding au monde !',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
                if (actual && previewStage == 0) ...[
                  const SizedBox(height: 15),
                  Text(
                    'Entreprises acquises et scellées : '
                    '${data.sealedTargetCount}/${HoldingConfig.topCount}',
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 7),
                  LinearProgressIndicator(
                    value: data.sealedTargetCount / HoldingConfig.topCount,
                    color: HoldingColors.lightBlue,
                    backgroundColor: const Color(0xFF34343E),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    data.isPaused
                        ? 'En pause · ${data.pauseTicker ?? 'titre inconnu'}'
                              '${data.pausePriceMinor == null ? '' : ' · cours ${HoldingRules.exactLira(BigInt.from(data.pausePriceMinor!))}'}'
                              '${data.pauseNote == null ? '' : '\n${data.pauseNote}'}'
                        : stageRemaining == null
                        ? 'Durée : 720 min · 12 h'
                        : 'Acquisition en cours · '
                              '${_formatDuration(stageRemaining)} restantes sur 12 h',
                    style: TextStyle(
                      color: data.isPaused
                          ? HoldingColors.red
                          : HoldingColors.muted,
                    ),
                  ),
                  if (data.isPaused) ...[
                    const SizedBox(height: 12),
                    HoldingPrimaryButton(
                      label: 'Reprendre les acquisitions',
                      onPressed: controller.busy
                          ? null
                          : () => _resume(context),
                    ),
                  ],
                ] else if (actual && previewStage > 0 && previewStage < 5) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Progression · ${_formatPercent(data.stageProgress)} · '
                    '${stageRemaining == null ? '—' : _formatDuration(stageRemaining)} '
                    'restantes sur '
                    '${HoldingConfig.stageDurationsMinutes[previewStage]} min',
                    style: const TextStyle(color: HoldingColors.lightBlue),
                  ),
                  const SizedBox(height: 7),
                  LinearProgressIndicator(
                    value: data.stageProgress,
                    color: HoldingColors.lightBlue,
                    backgroundColor: const Color(0xFF34343E),
                  ),
                ] else if (previewStage < 5) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Durée prévue : ${HoldingConfig.stageDurationsMinutes[previewStage]} min',
                    style: const TextStyle(color: HoldingColors.lightBlue),
                  ),
                ],
                if (previewStage == 5 && actual) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Revenu net réel : '
                    '${HoldingRules.exactLira(data.actualNetIncomeMinor)}',
                    style: const TextStyle(color: HoldingColors.lightBlue),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Valeur actuelle du portefeuille : '
                    '${HoldingRules.exactLira(data.currentPortfolioValueMinor)}',
                    style: const TextStyle(color: HoldingColors.lightBlue),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Étapes',
            style: TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          for (var index = 0; index < 6; index++)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                index < (data.currentStage ?? 0)
                    ? Icons.check_circle_rounded
                    : index > (data.currentStage ?? 0)
                    ? Icons.lock_rounded
                    : Icons.circle_outlined,
                color: index <= (data.currentStage ?? 0)
                    ? HoldingColors.lightBlue
                    : const Color(0xFF6E7286),
                size: 18,
              ),
              title: Text(
                'Palier $index : ${stageInfo(index).title}',
                style: TextStyle(
                  color: index <= (data.currentStage ?? 0)
                      ? Colors.white
                      : HoldingColors.muted,
                  fontSize: 14,
                ),
              ),
              onTap: index <= (data.currentStage ?? 0)
                  ? () => onOpenStage(index)
                  : null,
            ),
        ],
      );
    },
  );

  static HoldingStageInfo stageInfo(int stage) => switch (stage) {
    0 => const HoldingStageInfo(
      title: 'Acquisition et scellement',
      description:
          'Les parts flottantes manquantes des 40 titres sont acquises une entreprise après l’autre, puis scellées. La progression suit l’horodatage et continue lorsque l’application est fermée.',
    ),
    1 => const HoldingStageInfo(
      title: 'Étude du marché',
      description:
          'Les 40 titres sont acquis. La Holding analyse le marché avant les étapes suivantes.',
    ),
    2 => const HoldingStageInfo(
      title: 'Négociation',
      description:
          'La Holding étudie les possibilités de participations sans générer de revenu fixe.',
    ),
    3 => const HoldingStageInfo(
      title: 'Acquisition des participations négociées',
      description:
          'Les prises de participation supplémentaires ne sont pas simulées tant que les règles économiques correspondantes ne sont pas définies.',
    ),
    4 => const HoldingStageInfo(
      title: 'Approbation du conseil',
      description:
          'Le conseil d’administration examine le portefeuille avant l’activation de la gestion permanente.',
    ),
    _ => const HoldingStageInfo(
      title: 'Gestion du portefeuille et du rendement',
      description:
          'Les résultats proviennent des dividendes réels et des opérations enregistrées.',
    ),
  };

  int? _remainingMs(HoldingSnapshot data, int stage) {
    if (stage != data.currentStage || data.stageEndsAtMs == null) return null;
    return (data.stageEndsAtMs! - data.nowMs).clamp(0, 1 << 62);
  }

  String _formatDuration(int milliseconds) {
    final minutes = milliseconds ~/ 60000;
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    return hours > 0 ? '$hours h $remainder min' : '$remainder min';
  }

  String _formatPercent(double value) => '${(value * 100).round()} %';

  Future<void> _resume(BuildContext context) async {
    final result = await controller.resume();
    if (!context.mounted || result == HoldingActionResult.success) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Solde insuffisant ou reprise impossible.')),
    );
  }
}

class HoldingStageInfo {
  const HoldingStageInfo({required this.title, required this.description});

  final String title;
  final String description;
}
