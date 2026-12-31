import 'package:flutter/material.dart';

import '../../data/holding_models.dart';
import '../../rules/holding_config.dart';
import '../../rules/holding_rules.dart';
import '../holding_controller.dart';
import 'holding_stage_screen.dart';
import 'holding_widgets.dart';

class HoldingHomeScreen extends StatelessWidget {
  const HoldingHomeScreen({
    super.key,
    required this.controller,
    required this.onOpenStage,
    required this.onOpenInfos,
    this.onBack,
  });

  final HoldingController controller;
  final ValueChanged<int> onOpenStage;
  final VoidCallback onOpenInfos;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final data = controller.snapshot!;
      final stage = data.currentStage ?? 0;
      final info = HoldingStageScreen.stageInfo(stage);
      return HoldingPage(
        title: data.name ?? 'Société holding',
        roundedHeader: true,
        onBack: onBack,
        trailing: IconButton(
          tooltip: 'Informations',
          onPressed: onOpenInfos,
          icon: const Icon(Icons.settings_rounded, color: Colors.white),
          style: IconButton.styleFrom(
            backgroundColor: Colors.white24,
            minimumSize: const Size.square(44),
          ),
        ),
        children: [
          Container(
            height: 170,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(
                colors: [Color(0xFF26212D), Color(0xFF17171C)],
              ),
            ),
            child: const Icon(
              Icons.account_balance_rounded,
              size: 72,
              color: HoldingColors.violet,
            ),
          ),
          const SizedBox(height: 14),
          HoldingCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Palier $stage',
                  style: const TextStyle(color: HoldingColors.lightBlue),
                ),
                const SizedBox(height: 4),
                Text(
                  info.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  info.description,
                  style: const TextStyle(
                    color: HoldingColors.muted,
                    height: 1.45,
                  ),
                ),
                if (stage == 0) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Acquisitions et scellement : '
                    '${data.sealedTargetCount}/${HoldingConfig.topCount}',
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 7),
                  LinearProgressIndicator(
                    value: data.sealedTargetCount / HoldingConfig.topCount,
                    color: HoldingColors.lightBlue,
                    backgroundColor: const Color(0xFF34343E),
                  ),
                ] else if (stage > 0 && stage < 5) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Progression · ${_formatPercent(data.stageProgress)} · '
                    '${_remainingLabel(data)} restantes',
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 7),
                  LinearProgressIndicator(
                    value: data.stageProgress,
                    color: HoldingColors.lightBlue,
                    backgroundColor: const Color(0xFF34343E),
                  ),
                ],
                if (data.isPaused) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Acquisition en pause · ${data.pauseTicker ?? 'titre inconnu'}'
                    '${data.pausePriceMinor == null ? '' : ' · cours ${HoldingRules.exactLira(BigInt.from(data.pausePriceMinor!))}'}'
                    '${data.pauseNote == null ? '' : '\n${data.pauseNote}'}',
                    style: const TextStyle(color: HoldingColors.red),
                  ),
                  if (data.pauseNote?.startsWith('Fonds insuffisants') ?? false)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'À ajouter au Compte Titres : '
                        '${HoldingRules.exactLira(data.missingForResumeMinor)}',
                        style: const TextStyle(color: HoldingColors.red),
                      ),
                    ),
                  const SizedBox(height: 10),
                  HoldingPrimaryButton(
                    label: 'Reprendre les acquisitions',
                    onPressed: controller.busy ? null : () => _resume(context),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Étapes',
            style: TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          for (var index = 0; index <= stage; index++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: InkWell(
                onTap: index <= stage ? () => onOpenStage(index) : null,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Icon(
                        index < stage
                            ? Icons.check_circle_rounded
                            : index > stage
                            ? Icons.lock_rounded
                            : Icons.circle_outlined,
                        size: 17,
                        color: index <= stage
                            ? HoldingColors.lightBlue
                            : const Color(0xFF6E7286),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          'Palier $index : ${HoldingStageScreen.stageInfo(index).title}',
                          style: TextStyle(
                            color: index <= stage
                                ? Colors.white
                                : HoldingColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (controller.error != null)
            Text(
              'Mise à jour Holding impossible : ${controller.error}',
              style: const TextStyle(color: HoldingColors.red),
            ),
          if (stage >= 5)
            HoldingCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Revenu net réel',
                    style: TextStyle(color: HoldingColors.muted),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    HoldingRules.exactLira(data.actualNetIncomeMinor),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Valeur actuelle du portefeuille',
                    style: TextStyle(color: HoldingColors.muted),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    HoldingRules.exactLira(data.currentPortfolioValueMinor),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _benchmarkLabel(data),
                    style: const TextStyle(
                      color: HoldingColors.lightBlue,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );

  Future<void> _resume(BuildContext context) async {
    final result = await controller.resume();
    if (!context.mounted || result == HoldingActionResult.success) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result == HoldingActionResult.insufficientFunds
              ? 'Solde insuffisant : ajoutez le montant manquant au Compte Titres.'
              : 'Impossible de reprendre les acquisitions.',
        ),
      ),
    );
  }

  String _benchmarkLabel(HoldingSnapshot data) {
    final portfolioBasis = data.targets.fold(
      BigInt.from(data.acquisitionCostMinor) +
          BigInt.from(data.cashMinor) +
          BigInt.from(data.reserveMinor),
      (total, target) =>
          total +
          BigInt.from(target.alreadyOwnedShares) *
              BigInt.from(target.refPriceMinor),
    );
    return HoldingRules.portfolioOutperformsIndex(
          currentPortfolioValueMinor: data.currentPortfolioValueMinor,
          actualNetIncomeMinor: data.actualNetIncomeMinor,
          portfolioBasisMinor: portfolioBasis,
          indexValueMinor: data.indexValueMinor,
          indexBasisMinor: data.indexBasisMinor,
        )
        ? 'Bonne performance face à l’indice des 40 titres'
        : 'Sous-performance face à l’indice des 40 titres';
  }

  String _formatPercent(double value) => '${(value * 100).round()} %';

  String _remainingLabel(HoldingSnapshot data) {
    final remaining = data.stageEndsAtMs == null
        ? 0
        : (data.stageEndsAtMs! - data.nowMs).clamp(0, 1 << 62);
    final minutes = remaining ~/ 60000;
    final hours = minutes ~/ 60;
    final minutesPart = minutes % 60;
    return hours > 0 ? '$hours h $minutesPart min' : '$minutesPart min';
  }
}
