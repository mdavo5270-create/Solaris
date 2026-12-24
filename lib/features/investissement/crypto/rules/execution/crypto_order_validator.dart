enum CryptoFailure {
  invalidAmount,
  insufficientFunds,
  stockExhausted,
  priceExpired,
  insufficientHoldings,
  alreadyOwned,
  realMoneyUnavailable,
  clockRollback,
  operationsSuspended,
}

class CryptoResult {
  const CryptoResult.success() : failure = null, missingMinor = 0;
  const CryptoResult.failed(
    CryptoFailure this.failure, {
    this.missingMinor = 0,
  });

  final CryptoFailure? failure;
  final int missingMinor;

  bool get isSuccess => failure == null;
}

class CryptoOrderValidator {
  const CryptoOrderValidator();

  CryptoResult buy({
    required bool expired,
    required int units,
    required int availableUnits,
    required int totalMinor,
    required int balanceMinor,
  }) {
    if (expired) return const CryptoResult.failed(CryptoFailure.priceExpired);
    if (units <= 0) {
      return const CryptoResult.failed(CryptoFailure.invalidAmount);
    }
    if (units > availableUnits) {
      return const CryptoResult.failed(CryptoFailure.stockExhausted);
    }
    return funds(totalMinor, balanceMinor);
  }

  CryptoResult sell({
    required bool expired,
    required int units,
    required int heldUnits,
    required int netMinor,
  }) {
    if (expired) return const CryptoResult.failed(CryptoFailure.priceExpired);
    if (units <= 0 || netMinor <= 0) {
      return const CryptoResult.failed(CryptoFailure.invalidAmount);
    }
    if (units > heldUnits) {
      return const CryptoResult.failed(CryptoFailure.insufficientHoldings);
    }
    return const CryptoResult.success();
  }

  CryptoResult funds(int totalMinor, int balanceMinor) {
    if (totalMinor <= 0) {
      return const CryptoResult.failed(CryptoFailure.invalidAmount);
    }
    if (totalMinor > balanceMinor) {
      return CryptoResult.failed(
        CryptoFailure.insufficientFunds,
        missingMinor: totalMinor - balanceMinor,
      );
    }
    return const CryptoResult.success();
  }
}
