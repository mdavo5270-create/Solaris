import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/business/holding/data/holding_models.dart';
import 'package:solaris/features/business/holding/rules/holding_config.dart';
import 'package:solaris/features/business/holding/rules/holding_rules.dart';

void main() {
  List<HoldingCompanyShare> companies({
    int count = 40,
    int ownedShares = 0,
    int dividendYieldBps = 0,
  }) => [
    for (var index = 0; index < count; index++)
      HoldingCompanyShare(
        ticker: 'T${index.toString().padLeft(2, '0')}',
        totalShares: 1000 + index,
        floatShares: 101,
        currentPriceMinor: 10_000 + index,
        ownedShares: ownedShares,
        dividendYieldBps: dividendYieldBps,
      ),
  ];

  test(
    'classe les capitalisations décroissantes et limite le snapshot à 40',
    () {
      final input = [
        ...companies(),
        const HoldingCompanyShare(
          ticker: 'TOP',
          totalShares: 2_000_000,
          floatShares: 1,
          currentPriceMinor: 2_000_000,
          ownedShares: 0,
          dividendYieldBps: 0,
        ),
      ];

      final targets = HoldingRules.topTargets(input);

      expect(targets, hasLength(HoldingConfig.topCount));
      expect(targets.first.ticker, 'TOP');
      expect(targets.last.ticker, 'T01');
    },
  );

  test('le seuil de 5 % est arrondi au supérieur titre par titre', () {
    expect(HoldingRules.minRequiredShares(101), 6);
    final result = HoldingRules.conditions(
      topCompanies: companies(ownedShares: 5),
      stockCashMinor: 1 << 60,
      businessCashMinor: HoldingConfig.businessCashRequiredMinor,
      holdingExists: false,
    );

    expect(result.markedCompanies, 0);
    expect(result.markedCompaniesReady, isFalse);
    expect(
      HoldingRules.conditions(
        topCompanies: companies(ownedShares: 6),
        stockCashMinor: 1 << 60,
        businessCashMinor: HoldingConfig.businessCashRequiredMinor,
        holdingExists: false,
      ).markedCompaniesReady,
      isTrue,
    );
  });

  test(
    'les trois conditions sont indépendantes et bloquent la seconde Holding',
    () {
      final top = companies(ownedShares: 6);
      final stockNeed = HoldingRules.requiredStockCashMinor(top);
      final businessNeed = HoldingConfig.businessCashRequiredMinor;

      expect(
        HoldingRules.conditions(
          topCompanies: top,
          stockCashMinor: stockNeed.toInt(),
          businessCashMinor: businessNeed - 1,
          holdingExists: false,
        ).canCreate,
        isFalse,
      );
      expect(
        HoldingRules.conditions(
          topCompanies: top,
          stockCashMinor: stockNeed.toInt() - 1,
          businessCashMinor: businessNeed,
          holdingExists: false,
        ).stockCashReady,
        isFalse,
      );
      expect(
        HoldingRules.conditions(
          topCompanies: top,
          stockCashMinor: stockNeed.toInt(),
          businessCashMinor: businessNeed,
          holdingExists: true,
        ).canCreate,
        isFalse,
      );
    },
  );

  test('budget inclut dix pour cent et ne rachète pas les parts détenues', () {
    final noShares = companies();
    final partiallyOwned = companies(ownedShares: 50);
    final gross = HoldingRules.remainingFloatValue(noShares);
    final partialGross = HoldingRules.remainingFloatValue(partiallyOwned);
    expect(partialGross, lessThan(gross));
    expect(
      HoldingRules.requiredStockCashMinor(noShares),
      (gross * BigInt.from(11000) + BigInt.from(9999)) ~/ BigInt.from(10000),
    );
  });

  test('l’acquisition palier 0 s’arrête au terme exact de 720 minutes', () {
    const duration = 720 * 60 * 1000;
    expect(
      HoldingRules.dueAcquisitions(
        elapsedMs: duration - 1,
        durationMs: duration,
        totalTargets: 40,
      ),
      39,
    );
    expect(
      HoldingRules.dueAcquisitions(
        elapsedMs: duration,
        durationMs: duration,
        totalTargets: 40,
      ),
      40,
    );
    expect(HoldingConfig.stageDurationsMinutes, [720, 600, 120, 240, 20]);
  });

  test('compare les rendements contre l’indice sans division flottante', () {
    expect(
      HoldingRules.outperformsIndex(
        portfolioValueMinor: BigInt.from(120),
        portfolioBasisMinor: BigInt.from(100),
        indexValueMinor: BigInt.from(115),
        indexBasisMinor: BigInt.from(100),
      ),
      isTrue,
    );
    expect(
      HoldingRules.outperformsIndex(
        portfolioValueMinor: BigInt.from(110),
        portfolioBasisMinor: BigInt.from(120),
        indexValueMinor: BigInt.from(115),
        indexBasisMinor: BigInt.from(100),
      ),
      isFalse,
    );
  });

  test(
    'la capitalisation inclut réserve et parts détenues avant scellement',
    () {
      final company = const HoldingCompanyShare(
        ticker: 'T00',
        totalShares: 100,
        floatShares: 10,
        currentPriceMinor: 5,
        ownedShares: 3,
        dividendYieldBps: 0,
      );
      final target = HoldingTargetSnapshot(
        ticker: 'T00',
        rank: 1,
        totalShares: 100,
        floatShares: 10,
        minRequiredShares: 1,
        alreadyOwnedShares: 2,
        refPriceMinor: 4,
        currentPriceMinor: 5,
        acquiredCostMinor: 0,
        sealed: false,
      );
      final snapshot = HoldingSnapshot(
        topCompanies: [company],
        targets: [target],
        stockCashMinor: 0,
        businessCashMinor: 0,
        holdingExists: true,
        name: 'Holding',
        currentStage: 0,
        status: 'en_cours',
        stageStartedAtMs: 0,
        stageEndsAtMs: 1,
        reserveMinor: 100,
        cashMinor: 10,
        realizedGainsMinor: 0,
        realizedLossesMinor: 0,
        feesMinor: 0,
        dividendsTotalMinor: 0,
        acquisitionCostMinor: 0,
        nowMs: 0,
      );

      expect(snapshot.currentPortfolioValueMinor, BigInt.from(125));
      expect(snapshot.indexValueMinor, BigInt.from(50));
      expect(snapshot.indexBasisMinor, BigInt.from(40));
      final sealedSnapshot = HoldingSnapshot(
        topCompanies: [company],
        targets: [
          HoldingTargetSnapshot(
            ticker: target.ticker,
            rank: target.rank,
            totalShares: target.totalShares,
            floatShares: target.floatShares,
            minRequiredShares: target.minRequiredShares,
            alreadyOwnedShares: target.alreadyOwnedShares,
            refPriceMinor: target.refPriceMinor,
            currentPriceMinor: target.currentPriceMinor,
            acquiredCostMinor: target.acquiredCostMinor,
            sealed: true,
          ),
        ],
        stockCashMinor: 0,
        businessCashMinor: 0,
        holdingExists: true,
        name: 'Holding',
        currentStage: 0,
        status: 'en_cours',
        stageStartedAtMs: 0,
        stageEndsAtMs: 1,
        reserveMinor: 100,
        cashMinor: 10,
        realizedGainsMinor: 0,
        realizedLossesMinor: 0,
        feesMinor: 0,
        dividendsTotalMinor: 0,
        acquisitionCostMinor: 0,
        nowMs: 0,
      );
      expect(sealedSnapshot.currentPortfolioValueMinor, BigInt.from(160));
    },
  );

  test('le benchmark intègre le revenu net sans confondre l’indice', () {
    expect(
      HoldingRules.portfolioOutperformsIndex(
        currentPortfolioValueMinor: BigInt.from(100),
        actualNetIncomeMinor: BigInt.from(15),
        portfolioBasisMinor: BigInt.from(100),
        indexValueMinor: BigInt.from(110),
        indexBasisMinor: BigInt.from(100),
      ),
      isTrue,
    );
    expect(
      HoldingRules.portfolioOutperformsIndex(
        currentPortfolioValueMinor: BigInt.from(100),
        actualNetIncomeMinor: BigInt.from(-5),
        portfolioBasisMinor: BigInt.from(100),
        indexValueMinor: BigInt.from(110),
        indexBasisMinor: BigInt.from(100),
      ),
      isFalse,
    );
  });

  test('la progression BigInt traite les seuils nuls et très grands', () {
    expect(
      HoldingRules.progressRatio(BigInt.zero, BigInt.zero, ready: true),
      1,
    );
    expect(
      HoldingRules.progressRatio(BigInt.zero, BigInt.zero, ready: false),
      0,
    );
    final huge = BigInt.parse('1000000000000000000000000000000');
    expect(
      HoldingRules.progressRatio(huge, huge * BigInt.from(2), ready: false),
      closeTo(0.5, 0.000001),
    );
  });

  test('estime les dividendes selon le cycle de paiement Bourse réel', () {
    final hourly = HoldingRules.estimatedDividendMinorPerHour([
      const HoldingCompanyShare(
        ticker: 'TEST',
        totalShares: 10,
        floatShares: 400,
        currentPriceMinor: 1_000_000,
        ownedShares: 0,
        dividendYieldBps: 1000,
      ),
    ]);

    expect(hourly, BigInt.from(4_000_000));
  });

  test('abrège avec une décimale lisible', () {
    expect(
      HoldingRules.abbreviatedLira(BigInt.from(190_000_000_000)),
      '1,9 Md L',
    );
  });

  test('abrège les seuils vers le haut et formate la valeur entière', () {
    expect(
      HoldingRules.abbreviatedLira(
        BigInt.from(44_030_992_500_000),
        roundUp: true,
      ),
      '441,3 Md L',
    );
    expect(HoldingRules.exactLira(BigInt.parse('100000000')), '1 000 000,00 L');
  });
}
