import 'package:flutter/services.dart';

List<TextInputFormatter> decimalInputFormatters(int decimals) {
  if (decimals < 0) {
    throw ArgumentError.value(decimals, 'decimals');
  }
  if (decimals == 0) {
    return [FilteringTextInputFormatter.digitsOnly];
  }

  final allowedCharacters = FilteringTextInputFormatter.allow(
    RegExp(r'[0-9.,]'),
  );
  final validNumber = RegExp('^\\d*(?:[.,]\\d{0,$decimals})?\$');
  return [
    allowedCharacters,
    TextInputFormatter.withFunction(
      (oldValue, newValue) =>
          validNumber.hasMatch(newValue.text) ? newValue : oldValue,
    ),
  ];
}
