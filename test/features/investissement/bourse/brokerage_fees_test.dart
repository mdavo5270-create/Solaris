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
}
