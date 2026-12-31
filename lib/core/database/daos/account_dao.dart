import 'package:sqflite/sqflite.dart';

import '../app_database.dart';
import '../../engine/account_balance_events.dart';

class AccountDao {
  AccountDao({Future<Database> Function()? databaseProvider})
    : _databaseProvider = databaseProvider ?? (() => AppDatabase.instance);

  final Future<Database> Function() _databaseProvider;

  Future<Database> get _db => _databaseProvider();

  Future<List<Map<String, Object?>>> getAccounts() async {
    final db = await _db;
    final rows = await db.query(
      'bank_accounts',
      orderBy: 'created_at ASC, id ASC',
    );
    return rows.map(Map<String, Object?>.from).toList(growable: false);
  }

  Future<Map<String, Object?>?> getAccount(String id) async {
    final db = await _db;
    final rows = await db.query(
      'bank_accounts',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : Map<String, Object?>.from(rows.single);
  }

  Future<int> getBalanceMinor(String id) async {
    final account = await getAccount(id);
    return account?['balance_minor'] as int? ?? 0;
  }

  Future<String?> findAccountIdByNumber(String accountNumber) async {
    final db = await _db;
    final rows = await db.query(
      'bank_accounts',
      columns: const ['id'],
      where: 'account_number = ?',
      whereArgs: [accountNumber],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.single['id'] as String;
  }

  Future<bool> transfer({
    required String fromAccountId,
    required String toAccountId,
    required int amountMinor,
    required String kind,
  }) async {
    if (amountMinor < 100 ||
        fromAccountId == toAccountId ||
        !const {'deposit', 'withdraw', 'send', 'receive'}.contains(kind)) {
      return false;
    }

    final db = await _db;
    final transferred = await db.transaction((txn) async {
      final rows = await txn.query(
        'bank_accounts',
        columns: const ['id', 'balance_minor'],
        where: 'id IN (?, ?)',
        whereArgs: [fromAccountId, toAccountId],
      );
      if (rows.length != 2) return false;
      final balances = {
        for (final row in rows)
          row['id'] as String: row['balance_minor'] as int,
      };
      final fromBalance = balances[fromAccountId];
      final toBalance = balances[toAccountId];
      if (fromBalance == null ||
          toBalance == null ||
          fromBalance < amountMinor) {
        return false;
      }

      final debitCount = await txn.rawUpdate(
        'UPDATE bank_accounts SET balance_minor = balance_minor - ? WHERE id = ? AND balance_minor >= ?',
        [amountMinor, fromAccountId, amountMinor],
      );
      if (debitCount != 1) return false;
      final creditCount = await txn.rawUpdate(
        'UPDATE bank_accounts SET balance_minor = balance_minor + ? WHERE id = ?',
        [amountMinor, toAccountId],
      );
      if (creditCount != 1) {
        throw StateError('The destination account disappeared during transfer');
      }
      await txn.insert('bank_transfers', {
        'from_account_id': fromAccountId,
        'to_account_id': toAccountId,
        'amount_minor': amountMinor,
        'kind': kind,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
      return true;
    });
    if (transferred) AccountBalanceEvents.notify();
    return transferred;
  }

  Future<Map<String, Object?>> getProfile() async {
    final db = await _db;
    final rows = await db.query('game_profile', where: 'id = 1', limit: 1);
    if (rows.isEmpty) {
      throw StateError('Game profile was not initialized');
    }
    return Map<String, Object?>.from(rows.single);
  }

  Future<void> saveCardState({
    required String activeCardId,
    required Set<String> unlockedCardIds,
  }) async {
    if (!unlockedCardIds.contains(activeCardId)) {
      throw ArgumentError.value(
        activeCardId,
        'activeCardId',
        'The active card must be unlocked',
      );
    }
    final db = await _db;
    final changed = await db.update('game_profile', {
      'active_card_id': activeCardId,
      'unlocked_card_ids': unlockedCardIds.join(','),
    }, where: 'id = 1');
    if (changed != 1) {
      throw StateError('Game profile was not initialized');
    }
  }
}
