import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/format/money_format.dart';

void main() {
  group('L amount formatting', () {
    test('formats signed integer minor units with grouping and L', () {
      expect(formatLira(123456789), '1 234 567,89 L');
      expect(formatLira(-5), '−0,05 L');
    });

    test('preserves exact amounts above 2^53', () {
      final amount = BigInt.parse('9007199254740991');
      expect(formatBigIntLira(amount), '90 071 992 547 409,91 L');
      expect(parseLiraToMinor('90 071 992 547 409,91'), amount.toInt());
    });

    test(
      'parses localized decimal and grouped values without floating point',
      () {
        expect(parseLiraToMinor('1 234,56'), 123456);
        expect(parseLiraToMinor('1,234.56'), 123456);
        expect(parseLiraToMinor('1234.5'), 123450);
        expect(parseLiraToMinor('0,05'), 5);
      },
    );

    test('rejects malformed, over-precision, and overflowing values', () {
      expect(parseLiraToMinor('1,2345'), isNull);
      expect(parseLiraToMinor('abc'), isNull);
      expect(parseLiraToMinor('999999999999999999999999999999'), isNull);
    });
  });
}
