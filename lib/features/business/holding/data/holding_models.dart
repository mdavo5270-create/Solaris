import '../rules/holding_rules.dart';

class HoldingTargetSnapshot {
  const HoldingTargetSnapshot({
    required this.ticker,
    required this.rank,
    required this.totalShares,
    required this.floatShares,
    required this.minRequiredShares,
    required this.alreadyOwnedShares,
    required this.refPriceMinor,
    required this.currentPriceMinor,
    required this.acquiredCostMinor,
    required this.sealed,
  });

  final String ticker;
  final int rank;
  final int totalShares;
  final int floatShares;
  final int minRequiredShares;
  final int alreadyOwnedShares;
  final int refPriceMinor;
  final int currentPriceMinor;
  final int acquiredCostMinor;
  final bool sealed;

  int get missingShares =>
      (floatShares - alreadyOwnedShares).clamp(0, floatShares);
}

class HoldingSnapshot {
  const HoldingSnapshot({
    required this.topCompanies,
    required this.targets,
    required this.stockCashMinor,
    required this.businessCashMinor,
    required this.holdingExists,
    required this.name,
    required this.currentStage,
    required this.status,
    required this.stageStartedAtMs,
    required this.stageEndsAtMs,
    required this.reserveMinor,
    required this.cashMinor,
    required this.realizedGainsMinor,
    required this.realizedLossesMinor,
    required this.feesMinor,
    required this.dividendsTotalMinor,
    required this.acquisitionCostMinor,
    required this.nowMs,
    this.pauseTicker,
    this.pausePriceMinor,
    this.pauseNote,
  });

  final List<HoldingCompanyShare> topCompanies;
  final List<HoldingTargetSnapshot> targets;
  final int stockCashMinor;
  final int businessCashMinor;
  final bool holdingExists;
  final String? name;
  final int? currentStage;
  final String? status;
  final int? stageStartedAtMs;
  final int? stageEndsAtMs;
  final int reserveMinor;
  final int cashMinor;
  final int realizedGainsMinor;
  final int realizedLossesMinor;
  final int feesMinor;
  final int dividendsTotalMinor;
  final int acquisitionCostMinor;
  final int nowMs;
  final String? pauseTicker;
  final int? pausePriceMinor;
  final String? pauseNote;

  bool get isPaused => status == 'en_pause';
  bool get isClosed => status == 'cloturee';

  BigInt get actualNetIncomeMinor =>
      BigInt.from(dividendsTotalMinor) +
      BigInt.from(realizedGainsMinor) -
      BigInt.from(realizedLossesMinor) -
      BigInt.from(feesMinor);

  BigInt get indexValueMinor => targets.fold(
    BigInt.zero,
    (total, target) =>
        total +
        BigInt.from(target.floatShares) * BigInt.from(target.currentPriceMinor),
  );

  BigInt get indexBasisMinor => targets.fold(
    BigInt.zero,
    (total, target) =>
        total +
        BigInt.from(target.floatShares) * BigInt.from(target.refPriceMinor),
  );

  BigInt get currentPortfolioValueMinor {
    final companiesByTicker = {
      for (final company in topCompanies) company.ticker: company,
    };
    return targets.fold(BigInt.from(cashMinor) + BigInt.from(reserveMinor), (
      total,
      target,
    ) {
      final shares = target.sealed
          ? target.floatShares
          : (companiesByTicker[target.ticker]?.ownedShares ??
                    target.alreadyOwnedShares)
                .clamp(0, target.floatShares);
      return total +
          BigInt.from(shares) * BigInt.from(target.currentPriceMinor);
    });
  }

  int get sealedTargetCount => targets.where((target) => target.sealed).length;

  BigInt get pendingTargetCostMinor {
    final next = targets.where((target) => !target.sealed);
    if (next.isEmpty) return BigInt.zero;
    final target = next.first;
    final companies = topCompanies.where(
      (company) => company.ticker == target.ticker,
    );
    final owned = companies.isEmpty ? 0 : companies.first.ownedShares;
    final missing = (target.floatShares - owned).clamp(0, target.floatShares);
    return BigInt.from(missing) * BigInt.from(target.currentPriceMinor);
  }

  BigInt get missingForResumeMinor {
    final missing = pendingTargetCostMinor - BigInt.from(reserveMinor);
    return missing > BigInt.zero ? missing : BigInt.zero;
  }

  double get stageProgress {
    final started = stageStartedAtMs;
    final ends = stageEndsAtMs;
    if (started == null || ends == null || ends <= started) return 0;
    return ((nowMs - started) / (ends - started)).clamp(0, 1);
  }
}

enum HoldingActionResult {
  success,
  alreadyExists,
  conditionsNotMet,
  insufficientFunds,
  noSlotAvailable,
  invalidName,
  notPaused,
  unavailable,
}
