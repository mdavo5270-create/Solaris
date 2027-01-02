import 'package:sqflite/sqflite.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_constants.dart';
import '../../../../core/engine/account_balance_events.dart';
import '../rules/tax_rules.dart';
import 'tax_models.dart';

class TaxRepository {
  TaxRepository({Future<Database> Function()? databaseProvider})
    : _database = databaseProvider ?? (() => AppDatabase.instance);

  final Future<Database> Function() _database;
  static final BigInt _maxSafeMinor = (BigInt.one << 53) - BigInt.one;

  int _toSafeInt(BigInt value, String name) {
    if (value <= BigInt.zero || value > _maxSafeMinor) {
      throw StateError('$name exceeds the supported exact money range.');
    }
    return value.toInt();
  }

  Future<TaxSnapshot> read({int? nowMs}) async {
    final db = await _database();
    return db.transaction((txn) async {
      final events = await txn.query(
        'taxable_income_events',
        orderBy: 'created_at_ms ASC, id ASC',
      );
      final allocations = await txn.query('tax_payment_allocations');
      final paidByEvent = <int, BigInt>{};
      for (final allocation in allocations) {
        final eventId = allocation['taxable_event_id']! as int;
        paidByEvent.update(
          eventId,
          (paid) => paid + BigInt.from(allocation['amount_minor']! as int),
          ifAbsent: () => BigInt.from(allocation['amount_minor']! as int),
        );
      }

      final sourceTotals =
          <TaxSource, ({BigInt taxable, BigInt due, BigInt paid})>{};
      final periodTotals = <String, ({BigInt due, BigInt paid})>{};
      for (final row in events) {
        final source = TaxSourceDatabase.fromKey(row['source']! as String);
        final eventId = row['id']! as int;
        final taxable = BigInt.from(row['amount_minor']! as int);
        final due = BigInt.from(row['tax_due_minor']! as int);
        final paid = paidByEvent[eventId] ?? BigInt.zero;
        final sourceTotal =
            sourceTotals[source] ??
            (taxable: BigInt.zero, due: BigInt.zero, paid: BigInt.zero);
        sourceTotals[source] = (
          taxable: sourceTotal.taxable + taxable,
          due: sourceTotal.due + due,
          paid: sourceTotal.paid + paid,
        );
        final periodKey = row['period_key']! as String;
        final periodTotal =
            periodTotals[periodKey] ?? (due: BigInt.zero, paid: BigInt.zero);
        periodTotals[periodKey] = (
          due: periodTotal.due + due,
          paid: periodTotal.paid + paid,
        );
      }

      final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
      final periodRows = await txn.query(
        'tax_periods',
        orderBy: 'starts_at_ms DESC',
      );
      final periods = <TaxPeriodSummary>[];
      for (final row in periodRows) {
        final key = row['period_key']! as String;
        final total =
            periodTotals[key] ?? (due: BigInt.zero, paid: BigInt.zero);
        final status = total.due == total.paid
            ? 'paid'
            : now > (row['due_at_ms']! as int)
            ? 'due'
            : 'open';
        await txn.update(
          'tax_periods',
          {'status': status},
          where: 'period_key = ?',
          whereArgs: [key],
        );
        periods.add(
          TaxPeriodSummary(
            periodKey: key,
            dueMinor: total.due,
            paidMinor: total.paid,
            status: status,
          ),
        );
      }
      final paymentRows = await txn.query(
        'tax_payments',
        orderBy: 'created_at_ms DESC, id DESC',
      );
      return TaxSnapshot(
        sources: [
          for (final source in TaxSource.values)
            TaxSourceSummary(
              source: source,
              taxableMinor: sourceTotals[source]?.taxable ?? BigInt.zero,
              dueMinor: sourceTotals[source]?.due ?? BigInt.zero,
              paidMinor: sourceTotals[source]?.paid ?? BigInt.zero,
            ),
        ],
        periods: periods,
        payments: [
          for (final row in paymentRows)
            TaxPaymentHistory(
              periodKey: row['period_key']! as String,
              accountId: row['account_id']! as String,
              amountMinor: BigInt.from(row['amount_minor']! as int),
              createdAtMs: row['created_at_ms']! as int,
            ),
        ],
      );
    });
  }

  Future<TaxPaymentResult> payAllDue({
    String accountId = DatabaseConstants.accountChecking,
    int? nowMs,
  }) async {
    final db = await _database();
    final result = await db.transaction((txn) async {
      final events = await txn.query(
        'taxable_income_events',
        orderBy: 'created_at_ms ASC, id ASC',
      );
      final allocations = await txn.query('tax_payment_allocations');
      final paidByEvent = <int, BigInt>{};
      for (final row in allocations) {
        final id = row['taxable_event_id']! as int;
        paidByEvent.update(
          id,
          (value) => value + BigInt.from(row['amount_minor']! as int),
          ifAbsent: () => BigInt.from(row['amount_minor']! as int),
        );
      }
      final remainingByEvent = <int, BigInt>{};
      final remainingByPeriod = <String, BigInt>{};
      var totalDue = BigInt.zero;
      for (final event in events) {
        final id = event['id']! as int;
        final taxDue = BigInt.from(event['tax_due_minor']! as int);
        final remaining = taxDue - (paidByEvent[id] ?? BigInt.zero);
        if (remaining <= BigInt.zero) continue;
        final periodKey = event['period_key']! as String;
        remainingByEvent[id] = remaining;
        remainingByPeriod.update(
          periodKey,
          (amount) => amount + remaining,
          ifAbsent: () => remaining,
        );
        totalDue += remaining;
      }
      if (totalDue == BigInt.zero) return TaxPaymentResult.nothingDue;
      final due = _toSafeInt(totalDue, 'Tax total');
      final accounts = await txn.query(
        'bank_accounts',
        columns: const ['balance_minor'],
        where: 'id = ?',
        whereArgs: [accountId],
        limit: 1,
      );
      if (accounts.isEmpty) {
        throw StateError('Compte bancaire absent : $accountId');
      }
      final balance = accounts.single['balance_minor']! as int;
      if (balance < due) return TaxPaymentResult.insufficientFunds;
      final newBalance = balance - due;
      final changed = await txn.rawUpdate(
        'UPDATE bank_accounts SET balance_minor = balance_minor - ? '
        'WHERE id = ? AND balance_minor >= ?',
        [due, accountId, due],
      );
      if (changed != 1) return TaxPaymentResult.insufficientFunds;

      final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
      final paymentLedgerId = await txn.insert('account_ledger', {
        'account_id': accountId,
        'amount_minor': -due,
        'balance_after_minor': newBalance,
        'event_type': 'tax_payment',
        'reference': 'tax:${now.toString()}',
        'created_at_ms': now,
      });
      for (final entry in remainingByPeriod.entries) {
        final periodAmount = _toSafeInt(entry.value, 'Period tax total');
        final paymentId = await txn.insert('tax_payments', {
          'period_key': entry.key,
          'account_id': accountId,
          'amount_minor': periodAmount,
          'balance_after_minor': newBalance,
          'created_at_ms': now,
        });
        var amountToAllocate = entry.value;
        for (final event in events) {
          if (event['period_key'] != entry.key ||
              amountToAllocate == BigInt.zero) {
            continue;
          }
          final eventId = event['id']! as int;
          final available = remainingByEvent[eventId] ?? BigInt.zero;
          if (available == BigInt.zero) continue;
          final allocated = available <= amountToAllocate
              ? available
              : amountToAllocate;
          await txn.insert('tax_payment_allocations', {
            'payment_id': paymentId,
            'taxable_event_id': eventId,
            'amount_minor': _toSafeInt(allocated, 'Tax allocation'),
          });
          amountToAllocate -= allocated;
        }
        if (amountToAllocate != BigInt.zero) {
          throw StateError('Tax payment allocation did not reconcile.');
        }
        await txn.update(
          'tax_periods',
          {'status': 'paid'},
          where: 'period_key = ?',
          whereArgs: [entry.key],
        );
      }
      if (paymentLedgerId <= 0) {
        throw StateError('Account ledger did not record the tax payment.');
      }
      return TaxPaymentResult.paid;
    });
    if (result == TaxPaymentResult.paid) AccountBalanceEvents.notify();
    return result;
  }
}
