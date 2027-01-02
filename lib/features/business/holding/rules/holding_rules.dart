import 'dart:math' as math;

import 'holding_config.dart';

class HoldingCompanyShare {
  const HoldingCompanyShare({
    required this.ticker,
    required this.totalShares,
    required this.floatShares,
    required this.currentPriceMinor,
    required this.ownedShares,
    required this.dividendYieldBps,
  });

  final String ticker;
  final int totalShares;
  final int floatShares;
  final int currentPriceMinor;
  final int ownedShares;
  final int dividendYieldBps;
}

class HoldingConditionResult {
  const HoldingConditionResult({
    required this.markedCompanies,
    required this.markedCompaniesRequired,
    required this.stockCashMinor,
    required this.stockCashRequiredMinor,
    required this.businessCashMinor,
    required this.businessCashRequiredMinor,
    required this.holdingExists,
  });

  final int markedCompanies;
  final int markedCompaniesRequired;
  final BigInt stockCashMinor;
  final BigInt stockCashRequiredMinor;
  final BigInt businessCashMinor;
  final BigInt businessCashRequiredMinor;
  final bool holdingExists;

  bool get markedCompaniesReady => markedCompanies >= markedCompaniesRequired;
  bool get stockCashReady => stockCashMinor >= stockCashRequiredMinor;
  bool get businessCashReady => businessCashMinor >= businessCashRequiredMinor;
  bool get canCreate =>
      markedCompaniesReady &&
      stockCashReady &&
      businessCashReady &&
      !holdingExists;
}

abstract final class HoldingRules {
  static List<HoldingCompanyShare> topTargets(
    Iterable<HoldingCompanyShare> companies,
  ) {
    final sorted = companies.toList()
      ..sort((left, right) {
        final leftCap =
            BigInt.from(left.currentPriceMinor) * BigInt.from(left.totalShares);
        final rightCap =
            BigInt.from(right.currentPriceMinor) *
            BigInt.from(right.totalShares);
        final capOrder = rightCap.compareTo(leftCap);
        return capOrder == 0 ? left.ticker.compareTo(right.ticker) : capOrder;
      });
    return sorted.take(HoldingConfig.topCount).toList(growable: false);
  }

  static int minRequiredShares(int floatShares) =>
      ((BigInt.from(floatShares) * BigInt.from(HoldingConfig.minOwnershipPct) +
                  BigInt.from(99)) ~/
              BigInt.from(100))
          .toInt();

  static BigInt remainingFloatValue(Iterable<HoldingCompanyShare> companies) =>
      companies.fold(BigInt.zero, (total, company) {
        final missing = math.max(0, company.floatShares - company.ownedShares);
        return total +
            BigInt.from(company.currentPriceMinor) * BigInt.from(missing);
      });

  static BigInt requiredStockCashMinor(
    Iterable<HoldingCompanyShare> companies,
  ) {
    final base = remainingFloatValue(companies);
    final bps = BigInt.from(10000 + HoldingConfig.budgetMarginBps);
    final value = base * bps;
    return (value + BigInt.from(9999)) ~/ BigInt.from(10000);
  }

  static HoldingConditionResult conditions({
    required Iterable<HoldingCompanyShare> topCompanies,
    required int stockCashMinor,
    required int businessCashMinor,
    required bool holdingExists,
  }) {
    final top = topCompanies.take(HoldingConfig.topCount).toList();
    return HoldingConditionResult(
      markedCompanies: top
          .where(
            (company) =>
                company.ownedShares >= minRequiredShares(company.floatShares),
          )
          .length,
      markedCompaniesRequired: HoldingConfig.topCount,
      stockCashMinor: BigInt.from(stockCashMinor),
      stockCashRequiredMinor: requiredStockCashMinor(top),
      businessCashMinor: BigInt.from(businessCashMinor),
      businessCashRequiredMinor: BigInt.from(
        HoldingConfig.businessCashRequiredMinor,
      ),
      holdingExists: holdingExists,
    );
  }

  static BigInt estimatedDividendMinorPerHour(
    Iterable<HoldingCompanyShare> companies, {
    int ticksPerPayment = HoldingConfig.dividendPaymentTicks,
    int tickSeconds = HoldingConfig.marketTickSeconds,
  }) {
    if (ticksPerPayment <= 0 || tickSeconds <= 0) return BigInt.zero;
    final perPayment = companies.fold(BigInt.zero, (total, company) {
      final dividend =
          BigInt.from(company.floatShares) *
          BigInt.from(company.currentPriceMinor) *
          BigInt.from(company.dividendYieldBps) ~/
          BigInt.from(40000);
      return total + dividend;
    });
    return perPayment *
        BigInt.from(3600) ~/
        BigInt.from(ticksPerPayment * tickSeconds);
  }

  static int dueAcquisitions({
    required int elapsedMs,
    required int durationMs,
    required int totalTargets,
  }) {
    if (elapsedMs <= 0 || durationMs <= 0 || totalTargets <= 0) return 0;
    if (elapsedMs >= durationMs) return totalTargets;
    return (BigInt.from(elapsedMs) *
            BigInt.from(totalTargets) ~/
            BigInt.from(durationMs))
        .toInt();
  }

  static bool outperformsIndex({
    required BigInt portfolioValueMinor,
    required BigInt portfolioBasisMinor,
    required BigInt indexValueMinor,
    required BigInt indexBasisMinor,
  }) {
    if (portfolioBasisMinor <= BigInt.zero || indexBasisMinor <= BigInt.zero) {
      return false;
    }
    return (portfolioValueMinor - portfolioBasisMinor) * indexBasisMinor >=
        (indexValueMinor - indexBasisMinor) * portfolioBasisMinor;
  }

  static bool portfolioOutperformsIndex({
    required BigInt currentPortfolioValueMinor,
    required BigInt actualNetIncomeMinor,
    required BigInt portfolioBasisMinor,
    required BigInt indexValueMinor,
    required BigInt indexBasisMinor,
  }) => outperformsIndex(
    portfolioValueMinor: currentPortfolioValueMinor + actualNetIncomeMinor,
    portfolioBasisMinor: portfolioBasisMinor,
    indexValueMinor: indexValueMinor,
    indexBasisMinor: indexBasisMinor,
  );

  static double progressRatio(
    BigInt value,
    BigInt maximum, {
    required bool ready,
  }) {
    if (maximum <= BigInt.zero) return ready ? 1 : 0;
    if (value <= BigInt.zero) return 0;
    if (value >= maximum) return 1;
    const scale = 1000000;
    final scaled = value * BigInt.from(scale) ~/ maximum;
    return scaled.toDouble() / scale;
  }

  static String exactLira(BigInt minor) {
    final value = minor.abs();
    final whole = value ~/ BigInt.from(100);
    final fraction = (value % BigInt.from(100)).toString().padLeft(2, '0');
    final digits = whole.toString();
    final grouped = StringBuffer();
    for (var index = 0; index < digits.length; index++) {
      if (index > 0 && (digits.length - index) % 3 == 0) {
        grouped.write(' ');
      }
      grouped.write(digits[index]);
    }
    return '${minor.isNegative ? '−' : ''}$grouped,$fraction L';
  }

  static String abbreviatedLira(BigInt minor, {bool roundUp = false}) {
    final amount = minor.abs();
    final scales = <(BigInt, String)>[
      (BigInt.from(100_000_000_000), 'Md L'),
      (BigInt.from(100_000_000), 'M L'),
      (BigInt.from(100_000), 'k L'),
    ];
    for (final (scaleMinor, suffix) in scales) {
      if (amount < scaleMinor) continue;
      final hundredths = amount * BigInt.from(100) ~/ scaleMinor;
      final rounded =
          roundUp && amount * BigInt.from(100) % scaleMinor != BigInt.zero
          ? hundredths + BigInt.one
          : hundredths;
      final integer = roundUp
          ? (rounded + BigInt.from(99)) ~/ BigInt.from(100)
          : rounded ~/ BigInt.from(100);
      if (integer != BigInt.zero) {
        final hundredths = rounded % BigInt.from(100);
        final tenth = hundredths ~/ BigInt.from(10);
        final decimal = hundredths == BigInt.zero
            ? ''
            : ',${tenth == BigInt.zero ? '0' : tenth}';
        return '${minor.isNegative ? '-' : ''}$integer$decimal $suffix';
      }
    }
    final lira = amount ~/ BigInt.from(100);
    return '${minor.isNegative ? '-' : ''}$lira L';
  }
}
