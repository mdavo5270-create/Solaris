String formatLira(int minor) {
  return formatBigIntLira(BigInt.from(minor));
}

String formatBigIntLira(BigInt minor) {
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
  final sign = minor < BigInt.zero ? '−' : '';
  return '$sign$grouped,$fraction Lira';
}

String formatPercent(int scaledPercent, {int decimalPlaces = 2}) {
  if (decimalPlaces < 0 || decimalPlaces > 6) {
    throw ArgumentError.value(decimalPlaces, 'decimalPlaces');
  }
  var scale = 1;
  for (var index = 0; index < decimalPlaces; index++) {
    scale *= 10;
  }
  final absolute = scaledPercent.abs();
  final whole = absolute ~/ scale;
  final fraction = (absolute % scale).toString().padLeft(decimalPlaces, '0');
  final sign = scaledPercent < 0 ? '−' : '';
  return decimalPlaces == 0 ? '$sign$whole%' : '$sign$whole,$fraction%';
}

int? parseLiraToMinor(String input) {
  var value = input.trim().replaceAll(RegExp(r'[\s\u00a0\u202f]'), '');
  if (value.isEmpty) return null;

  var negative = false;
  if (value.startsWith('-') || value.startsWith('−')) {
    negative = true;
    value = value.substring(1);
  }
  if (value.isEmpty || value.contains(RegExp(r'[^0-9.,]'))) return null;

  final comma = value.lastIndexOf(',');
  final dot = value.lastIndexOf('.');
  final decimalSeparator = comma > dot ? ',' : (dot > comma ? '.' : null);
  String wholePart;
  String fractionPart = '';
  if (comma >= 0 && dot >= 0) {
    final separator = decimalSeparator!;
    final separatorIndex = value.lastIndexOf(separator);
    final suffix = value.substring(separatorIndex + 1);
    final prefix = value.substring(0, separatorIndex);
    final groupingSeparator = separator == ',' ? '.' : ',';
    final groups = prefix.split(groupingSeparator);
    if (suffix.isEmpty ||
        suffix.length > 2 ||
        groups.first.isEmpty ||
        groups.first.length > 3 ||
        groups.skip(1).any((group) => group.length != 3)) {
      return null;
    }
    wholePart = groups.join();
    fractionPart = suffix.padRight(2, '0');
  } else if (decimalSeparator != null) {
    final separatorIndex = value.lastIndexOf(decimalSeparator);
    final groups = value.split(decimalSeparator);
    if (groups.length == 1) return null;
    if (groups.length > 2 || groups.first.isEmpty) {
      if (groups.first.isEmpty ||
          groups.first.length > 3 ||
          groups.skip(1).any((group) => group.length != 3)) {
        return null;
      }
      wholePart = groups.join();
    } else {
      final suffix = groups.last;
      if (suffix.isEmpty) return null;
      if (suffix.length <= 2) {
        wholePart = value.substring(0, separatorIndex);
        fractionPart = suffix.padRight(2, '0');
      } else if (suffix.length == 3 &&
          groups.first.length <= 3 &&
          groups.first.isNotEmpty) {
        wholePart = groups.join();
      } else {
        return null;
      }
    }
  } else {
    wholePart = value;
  }

  if (wholePart.isEmpty || !RegExp(r'^\d+$').hasMatch(wholePart)) return null;
  final amount = BigInt.tryParse(wholePart);
  if (amount == null) return null;
  final minor =
      amount * BigInt.from(100) +
      BigInt.tryParse(fractionPart.isEmpty ? '0' : fractionPart)!;
  final signed = negative ? -minor : minor;
  return signed.isValidInt ? signed.toInt() : null;
}
