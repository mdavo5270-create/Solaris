const Map<String, int?> walletCardEarningsCapsMinor = {
  'base': 10000000,
  'silver': 100000000,
  'gold': 1000000000,
  'platinum': 10000000000,
  'diamond': 100000000000,
  'black': null,
};

int? walletCardEarningsCapMinor(String cardId) {
  final cap = walletCardEarningsCapsMinor[cardId];
  if (cap == null && !walletCardEarningsCapsMinor.containsKey(cardId)) {
    throw ArgumentError.value(cardId, 'cardId');
  }
  return cap;
}

int allowedEarningsMinor({
  required int balanceMinor,
  required int earningsMinor,
  required int? capMinor,
}) {
  if (earningsMinor <= 0) return 0;
  if (capMinor == null) return earningsMinor;
  final remaining = capMinor - balanceMinor;
  if (remaining <= 0) return 0;
  return earningsMinor < remaining ? earningsMinor : remaining;
}
