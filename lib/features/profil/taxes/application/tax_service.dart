import 'package:sqflite/sqflite.dart';

import '../rules/tax_rules.dart';

abstract final class TaxService {
  static final BigInt _maxSafeMinor = (BigInt.one << 53) - BigInt.one;

  static int _toSafeInt(BigInt value, String name) {
    if (value < BigInt.zero || value > _maxSafeMinor) {
      throw StateError('$name exceeds the supported exact money range.');
    }
    return value.toInt();
  }

  static Future<int?> recordTaxableEvent(
    DatabaseExecutor txn, {
    required TaxSource source,
    required String reference,
    required String description,
    required int amountMinor,
    required int atMs,
  }) async {
    if (amountMinor <= 0) return null;
    if (BigInt.from(amountMinor) > _maxSafeMinor) {
      throw StateError('Taxable amount exceeds the supported exact range.');
    }
    final duplicate = await txn.query(
      'taxable_income_events',
      columns: const ['id', 'description', 'amount_minor', 'tax_rate_bps'],
      where: 'source = ? AND reference = ?',
      whereArgs: [source.name, reference],
      limit: 1,
    );
    if (duplicate.isNotEmpty) {
      final existing = duplicate.single;
      if (existing['description'] != description ||
          existing['amount_minor'] != amountMinor ||
          existing['tax_rate_bps'] != source.rateBps) {
        throw StateError('A tax event reference was reused with new values.');
      }
      return existing['id']! as int;
    }

    final date = DateTime.fromMillisecondsSinceEpoch(atMs, isUtc: true);
    final periodKey =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}';
    final startsAt = DateTime.utc(date.year, date.month).millisecondsSinceEpoch;
    final endsAt = DateTime.utc(
      date.year,
      date.month + 1,
    ).subtract(const Duration(milliseconds: 1)).millisecondsSinceEpoch;
    final dueAt =
        endsAt + TaxRules.periodGraceDays * Duration.millisecondsPerDay;
    await txn.insert('tax_periods', {
      'period_key': periodKey,
      'starts_at_ms': startsAt,
      'ends_at_ms': endsAt,
      'due_at_ms': dueAt,
      'status': atMs > dueAt ? 'due' : 'open',
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    final amount = BigInt.from(amountMinor);
    final taxDue = TaxRules.taxDue(
      taxableMinor: amount,
      rateBps: source.rateBps,
    );
    return txn.insert('taxable_income_events', {
      'source': source.name,
      'reference': reference,
      'description': description,
      'period_key': periodKey,
      'amount_minor': _toSafeInt(amount, 'Taxable amount'),
      'tax_rate_bps': source.rateBps,
      'tax_due_minor': _toSafeInt(taxDue, 'Tax amount'),
      'created_at_ms': atMs,
    });
  }
}
