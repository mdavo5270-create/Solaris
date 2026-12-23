import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/format/money_format.dart';

void main() {
  group('Lira amount formatting', () {
    test('formats signed integer minor units with grouping and Lira', () {
      expect(formatLira(123456789), '1 234 567,89 Lira');
      expect(formatLira(-5), '−0,05 Lira');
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
