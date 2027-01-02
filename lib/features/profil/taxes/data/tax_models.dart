import '../rules/tax_rules.dart';

class TaxSourceSummary {
  const TaxSourceSummary({
    required this.source,
    required this.taxableMinor,
    required this.dueMinor,
    required this.paidMinor,
  });

  final TaxSource source;
  final BigInt taxableMinor;
  final BigInt dueMinor;
  final BigInt paidMinor;

  BigInt get outstandingMinor => dueMinor - paidMinor;
}

class TaxPeriodSummary {
  const TaxPeriodSummary({
    required this.periodKey,
    required this.dueMinor,
    required this.paidMinor,
    required this.status,
  });

  final String periodKey;
  final BigInt dueMinor;
  final BigInt paidMinor;
  final String status;

  BigInt get outstandingMinor => dueMinor - paidMinor;
}

class TaxPaymentHistory {
  const TaxPaymentHistory({
    required this.periodKey,
    required this.accountId,
    required this.amountMinor,
    required this.createdAtMs,
  });

  final String periodKey;
  final String accountId;
  final BigInt amountMinor;
  final int createdAtMs;
}

class TaxSnapshot {
  const TaxSnapshot({
    required this.sources,
    required this.periods,
    required this.payments,
  });

  final List<TaxSourceSummary> sources;
  final List<TaxPeriodSummary> periods;
  final List<TaxPaymentHistory> payments;

  BigInt get dueMinor =>
      sources.fold(BigInt.zero, (total, source) => total + source.dueMinor);

  BigInt get paidMinor =>
      sources.fold(BigInt.zero, (total, source) => total + source.paidMinor);

  BigInt get outstandingMinor => dueMinor - paidMinor;
}

enum TaxPaymentResult { paid, nothingDue, insufficientFunds }

extension TaxSourceDatabase on TaxSource {
  static TaxSource fromKey(String key) =>
      TaxSource.values.firstWhere((source) => source.name == key);
}
