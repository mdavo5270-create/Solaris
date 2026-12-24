import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/format/decimal_input_formatters.dart';

void main() {
  test(
    'autorise les chiffres et un seul séparateur avec la précision donnée',
    () {
      final formatters = decimalInputFormatters(2);
      final oldValue = const TextEditingValue(text: '12');

      var value = const TextEditingValue(text: '12,34');
      for (final formatter in formatters) {
        value = formatter.formatEditUpdate(oldValue, value);
      }
      expect(value.text, '12,34');

      value = const TextEditingValue(text: '12a');
      for (final formatter in formatters) {
        value = formatter.formatEditUpdate(oldValue, value);
      }
      expect(value.text, '12');

      value = const TextEditingValue(text: '12.345');
      for (final formatter in formatters) {
        value = formatter.formatEditUpdate(oldValue, value);
      }
      expect(value.text, '12');
    },
  );

  test('rejette un second séparateur décimal', () {
    final oldValue = const TextEditingValue(text: '12.3');
    var value = const TextEditingValue(text: '12.3,4');
    for (final formatter in decimalInputFormatters(2)) {
      value = formatter.formatEditUpdate(oldValue, value);
    }
    expect(value.text, oldValue.text);
  });

  test('une quantité à zéro décimale n’accepte que des chiffres', () {
    final oldValue = const TextEditingValue(text: '42');
    final value = FilteringTextInputFormatter.digitsOnly.formatEditUpdate(
      oldValue,
      const TextEditingValue(text: '4,2'),
    );
    expect(value.text, '42');
  });
}
