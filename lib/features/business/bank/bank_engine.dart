abstract final class BankRules {
  static const cycleMs = 20 * 60 * 1000;
  static const cyclesPerYear = 12;
  static const maxCatchUp = 504;
  static const maxLevel = 35;
  static const openingMinor = 2000000000;
  static const equityMinor = 1000000000;
  static final BigInt maxSafeMinor = (BigInt.one << 53) - BigInt.one;

  static BigInt capacity(int level) {
    if (level < 1 || level > maxLevel) {
      throw RangeError.range(level, 1, maxLevel, 'level');
    }
    return BigInt.from(openingMinor) *
        BigInt.from(136).pow(level - 1) ~/
        BigInt.from(100).pow(level - 1);
  }

  static int capacityMinor(int level) => _safeInt(capacity(level));

  static int upgradeCostMinor(int level) => capacityMinor(level) ~/ 5;

  static int upgradeMs(int level) => level * 30 * 60 * 1000;

  static int _safeInt(BigInt value) {
    if (value > maxSafeMinor) {
      throw StateError('Bank amount exceeds the exact money range.');
    }
    return value.toInt();
  }
}

int bankMulDiv(int value, int numerator, int denominator) {
  if (denominator <= 0) throw ArgumentError.value(denominator, 'denominator');
  final result =
      BigInt.from(value) * BigInt.from(numerator) ~/ BigInt.from(denominator);
  if (result > BankRules.maxSafeMinor || result < -BankRules.maxSafeMinor) {
    throw StateError('Bank calculation exceeds the exact money range.');
  }
  return result.toInt();
}

class BankCycle {
  BankCycle({
    required int equityMinor,
    required int depositsMinor,
    required int capacityMinor,
    required int stockReturnBps,
  }) {
    final room = capacityMinor - equityMinor - depositsMinor;
    final depositStep = capacityMinor ~/ 50;
    newDepositsMinor = room <= 0
        ? 0
        : room < depositStep
        ? room
        : depositStep;
    final total = equityMinor + depositsMinor + newDepositsMinor;
    creditMinor = bankMulDiv(total, 60 * 9, 100 * 100 * 12);
    final estateIncome = bankMulDiv(total, 12 * 8, 100 * 100 * 12);
    interestPaidMinor = bankMulDiv(
      depositsMinor + newDepositsMinor,
      3,
      100 * 12,
    );
    final defaults = bankMulDiv(total, 60 * 2, 100 * 100 * 12);
    final costs = bankMulDiv(total, 15, 10000);
    final market = bankMulDiv(total, 15 * stockReturnBps, 100 * 10000);
    grossMinor =
        creditMinor +
        estateIncome +
        market -
        interestPaidMinor -
        defaults -
        costs;
  }

  late final int newDepositsMinor;
  late final int creditMinor;
  late final int interestPaidMinor;
  late final int grossMinor;
}
