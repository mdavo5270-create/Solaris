/// Arithmétique entière sûre (mobile et web).
library;

const _safe = 9007199254740991;

/// a × b ~/ c sans dépassement : BigInt seulement quand c'est nécessaire.
int mulDiv(int a, int b, int c) {
  if (b == 0 || a == 0) return 0;
  if (a.abs() <= _safe ~/ b.abs()) return a * b ~/ c;
  final result = BigInt.from(a) * BigInt.from(b) ~/ BigInt.from(c);
  if (result > BigInt.from(_safe)) return _safe;
  if (result < BigInt.from(-_safe)) return -_safe;
  return result.toInt();
}

int clampInt(int value, int low, int high) =>
    value < low ? low : (value > high ? high : value);
