import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/investissement/bourse/catalog/stock_definition.dart';
import 'package:solaris/features/investissement/bourse/rules/execution/fill_calculator.dart';
import 'package:solaris/features/investissement/bourse/rules/execution/slippage_calculator.dart';
import 'package:solaris/features/investissement/bourse/rules/execution/spread_calculator.dart';
import 'package:solaris/features/investissement/bourse/rules/pricing/stock_market_config.dart';

const largeFloatStock = StockDefinition(
  ticker: 'BIG',
  name: 'Grande société',
  sector: 'Finance',
  initialPriceMinor: 100,
  totalShares: 9000000000000000,
  floatShares: 8000000000000000,
  dividendYieldBps: 0,
  betaBps: 100,
  volatility: MarketVolatility.low,
  growth: false,
);

const spreadStock = StockDefinition(
  ticker: 'SPREAD',
  name: 'Société à grand flottant',
  sector: 'Finance',
  initialPriceMinor: 1,
  totalShares: 9007199254740991,
  floatShares: 2000000,
  dividendYieldBps: 0,
  betaBps: 100,
  volatility: MarketVolatility.low,
  growth: false,
);

void main() {
  const stock = StockDefinition(
    ticker: 'TEST',
    name: 'Société test',
    sector: 'Technologie',
    initialPriceMinor: 10000,
    totalShares: 2000,
    floatShares: 1000,
    dividendYieldBps: 0,
    betaBps: 100,
    volatility: MarketVolatility.low,
    growth: false,
  );

  test('le slippage augmente les achats et dégrade les ventes', () {
    const calculator = FillCalculator();

    final buy = calculator.buy(stock: stock, midMinor: 10000, quantity: 200);
    final sell = calculator.sell(stock: stock, midMinor: 10000, quantity: 200);

    expect(buy.unitMinor, greaterThan(10000));
    expect(sell.unitMinor, lessThan(10000));
  });

  test('le slippage d’une vente est limité à un centime', () {
    const slippage = SlippageCalculator();

    expect(
      slippage.apply(stock: stock, baseMinor: 1, quantity: 2000, isBuy: false),
      1,
    );
  });

  test('le calcul du slippage évite le débordement des points de base', () {
    expect(
      const SlippageCalculator().apply(
        stock: largeFloatStock,
        baseMinor: 100,
        quantity: 1500000000000000,
      ),
      117,
    );
  });

  test('spread et montant brut restent exacts sur de gros nombres', () {
    const midMinor = 9007199254740991;
    final expectedSpread =
        BigInt.from(midMinor) * BigInt.from(8) ~/ BigInt.from(10000);

    expect(
      const SpreadCalculator().buySpreadMinor(spreadStock, midMinor),
      expectedSpread.toInt(),
    );
    expect(
      const FillResult(
        quantity: 3000000000,
        unitMinor: 3000000,
        feesMinor: 0,
      ).grossMinor,
      9000000000000000,
    );
  });

  test('FillCalculator applique les frais de la configuration injectée', () {
    const calculator = FillCalculator(
      config: StockMarketConfig(
        brokerageFeeBps: 100,
        brokerageFixedMinor: 1234,
      ),
    );

    final fill = calculator.buy(
      stock: largeFloatStock,
      midMinor: 1000000,
      quantity: 1,
    );
    final sell = calculator.sell(
      stock: largeFloatStock,
      midMinor: 1000000,
      quantity: 1,
    );

    expect(fill.feesMinor, 11242);
    expect(sell.feesMinor, 11226);
  });
}
