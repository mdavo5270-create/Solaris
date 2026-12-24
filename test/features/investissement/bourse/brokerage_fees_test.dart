import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/investissement/bourse/rules/execution/brokerage_fees.dart';
import 'package:solaris/features/investissement/bourse/rules/pricing/stock_market_config.dart';

void main() {
  test('brokerage fee is one Lira plus 0.2 percent of the order', () {
    const fees = BrokerageFees(config: StockMarketConfig());

    expect(fees.calculate(100000), 300);
    expect(fees.calculate(10000), 120);
    expect(fees.calculate(0), 0);
  });

  test('percentage fees remain exact for a large subtotal', () {
    const grossMinor = 9007199254740991;
    const fees = BrokerageFees(
      config: StockMarketConfig(brokerageFeeBps: 99, brokerageFixedMinor: 123),
    );
    final expected =
        BigInt.from(123) +
        BigInt.from(grossMinor) * BigInt.from(99) ~/ BigInt.from(10000);

    expect(fees.calculate(grossMinor), expected.toInt());
  });
}
