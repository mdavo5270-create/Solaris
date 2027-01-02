import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../../engine/account_balance_events.dart';
import '../app_database.dart';
import '../database_constants.dart';

class DebugAccountCreditDao {
  DebugAccountCreditDao({Future<Database> Function()? databaseProvider})
    : _databaseProvider = databaseProvider ?? (() => AppDatabase.instance);

  static final _maxSqliteInteger = BigInt.parse('9223372036854775807');
  static final BigInt targetBalanceMinor = BigInt.parse('9007199254740991');

  static const _accountIds = [
    DatabaseConstants.accountChecking,
    DatabaseConstants.accountStocks,
    DatabaseConstants.accountImmobilier,
    DatabaseConstants.accountCrypto,
    DatabaseConstants.accountBusiness,
  ];

  final Future<Database> Function() _databaseProvider;

  Future<int> creditCheckingToTarget(BigInt targetBalanceMinor) async {
    if (!kDebugMode) {
      throw StateError(
        'Les crédits de test sont uniquement disponibles en debug.',
      );
    }
    if (targetBalanceMinor < BigInt.zero ||
        targetBalanceMinor > _maxSqliteInteger) {
      throw ArgumentError.value(
        targetBalanceMinor,
        'targetBalanceMinor',
        'Le solde cible doit tenir dans un entier SQLite signé.',
      );
    }

    final db = await _databaseProvider();
    final credited = await db.transaction((txn) async {
      final rows = await txn.query(
        'bank_accounts',
        columns: const ['balance_minor'],
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountChecking],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw StateError('Le compte courant est absent.');
      }

      final current = BigInt.from(rows.single['balance_minor']! as int);
      if (current > targetBalanceMinor) {
        throw StateError(
          'Le solde actuel dépasse déjà le montant cible demandé.',
        );
      }
      if (current == targetBalanceMinor) return 0;

      final amount = targetBalanceMinor - current;
      final amountMinor = amount.toInt();
      final targetMinor = targetBalanceMinor.toInt();
      final changed = await txn.rawUpdate(
        'UPDATE bank_accounts SET balance_minor = ? '
        'WHERE id = ? AND balance_minor = ?',
        [targetMinor, DatabaseConstants.accountChecking, current.toInt()],
      );
      if (changed != 1) {
        throw StateError(
          'Le solde du compte courant a changé pendant le crédit.',
        );
      }
      await txn.insert('debug_account_credit_ledger', {
        'account_id': DatabaseConstants.accountChecking,
        'amount_minor': amountMinor,
        'balance_after_minor': targetMinor,
        'event_type': 'debug_credit',
        'note': 'Crédit de test/debug du compte courant à la cible demandée.',
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
      return amountMinor;
    });

    if (credited > 0) AccountBalanceEvents.publish();
    return credited;
  }

  Future<Map<String, int>> creditAllAccountsToDebugCap() async {
    if (!kDebugMode) {
      throw StateError(
        'Les crédits de test sont uniquement disponibles en debug.',
      );
    }

    final db = await _databaseProvider();
    final credited = await db.transaction((txn) async {
      final rows = await txn.query(
        'bank_accounts',
        columns: const ['id', 'balance_minor'],
        where: 'id IN (?, ?, ?, ?, ?)',
        whereArgs: _accountIds,
      );
      final balances = {
        for (final row in rows)
          row['id']! as String: row['balance_minor']! as int,
      };
      if (balances.length != _accountIds.length) {
        throw StateError('Un ou plusieurs comptes du mode test sont absents.');
      }

      final updates = <String, int>{};
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final id in _accountIds) {
        final current = BigInt.from(balances[id]!);
        if (current >= targetBalanceMinor) continue;
        final amount = targetBalanceMinor - current;
        final amountMinor = amount.toInt();
        final balanceAfter = targetBalanceMinor.toInt();
        final changed = await txn.rawUpdate(
          'UPDATE bank_accounts SET balance_minor = ? '
          'WHERE id = ? AND balance_minor = ?',
          [balanceAfter, id, balances[id]],
        );
        if (changed != 1) {
          throw StateError(
            'Le solde du compte $id a changé pendant le crédit.',
          );
        }
        await txn.insert('debug_account_credit_ledger', {
          'account_id': id,
          'amount_minor': amountMinor,
          'balance_after_minor': balanceAfter,
          'event_type': 'debug_credit',
          'note': 'Crédit de test/debug jusqu’au plafond sécurisé.',
          'created_at': now,
        });
        updates[id] = amountMinor;
      }
      return updates;
    });

    if (credited.isNotEmpty) AccountBalanceEvents.publish();
    return Map.unmodifiable(credited);
  }
}
