import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/engine/offline_calculator.dart';

void main() {
  const calculator = OfflineCalculator();

  test('advances one tick for each 50 complete seconds', () {
    final last = DateTime.utc(2026, 1, 1);
    expect(
      calculator.calculateTicks(last.add(const Duration(seconds: 49)), last),
      0,
    );
    expect(
      calculator.calculateTicks(last.add(const Duration(seconds: 50)), last),
      1,
    );
  });

  test('caps catch-up at five hours and refuses a backwards clock', () {
    final last = DateTime.utc(2026, 1, 1);
    expect(
      calculator.calculateTicks(last.add(const Duration(days: 1)), last),
      360,
    );
    expect(
      calculator.calculateTicks(
        last.subtract(const Duration(seconds: 50)),
        last,
      ),
      0,
    );
  });
}
