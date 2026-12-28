import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/account_dao.dart';
import '../../../core/database/database_constants.dart';
import '../rules/business_config.dart';
import '../rules/business_rules.dart';
import 'models/business_models.dart';

abstract interface class BusinessStore {
  Future<BusinessSnapshot> read();
  Future<SlotPurchaseResult> buySlot();
  Future<bool> transfer(BusinessTransferKind kind, int amountMinor);
}

class BusinessRepository implements BusinessStore {
  BusinessRepository({Future<Database> Function()? databaseProvider})
    : _database = databaseProvider ?? (() => AppDatabase.instance);

  final Future<Database> Function() _database;

  @override
  Future<BusinessSnapshot> read() async {
    final db = await _database();
    return db.transaction((txn) async {
      final accounts = {
        for (final row in await txn.query('bank_accounts'))
          row['id']! as String: row,
      };
      final business = accounts[DatabaseConstants.accountBusiness]!;
      final profile = await txn.query('game_profile', where: 'id = 1');
      final state = await txn.query('business_state', where: 'id = 1');
      final companyRows = await txn.query(
        'business_companies',
        orderBy: 'created_at_ms ASC, id ASC',
      );
      return BusinessSnapshot(
        checkingBalanceMinor:
            accounts[DatabaseConstants.accountChecking]!['balance_minor']!
                as int,
        balanceMinor: business['balance_minor']! as int,
        accountNumber: business['account_number']! as String,
        playerName: profile.single['player_name']! as String,
        slotsOwned: state.single['slots_owned']! as int,
        companies: [
          for (final row in companyRows)
            BusinessCategory.values.firstWhere(
              (category) => category.name == row['category'],
              orElse: () => throw StateError(
                'Catégorie Business inconnue : ${row['category']}',
              ),
            ),
        ],
      );
    });
  }

  @override
  Future<SlotPurchaseResult> buySlot() async {
    final db = await _database();
    return db.transaction((txn) async {
      final state = await txn.query('business_state', where: 'id = 1');
      final owned = state.single['slots_owned']! as int;
      final account = await txn.query(
        'bank_accounts',
        columns: const ['balance_minor'],
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountBusiness],
      );
      final balance = account.single['balance_minor']! as int;
      final price = BusinessRules.nextSlotPriceMinor(owned);
      if (price > BigInt.from(balance)) {
        return SlotPurchaseResult.insufficientFunds;
      }
      final amount = price.toInt();
      await txn.rawUpdate(
        'UPDATE bank_accounts SET balance_minor = balance_minor - ? WHERE id = ?',
        [amount, DatabaseConstants.accountBusiness],
      );
      await txn.update('business_state', {
        'slots_owned': owned + 1,
      }, where: 'id = 1');
      await txn.insert('business_slot_ledger', {
        'slot_number': owned + 1,
        'amount_minor': amount,
        'balance_after_minor': balance - amount,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
      return SlotPurchaseResult.success;
    });
  }

  /// Atomique et journalisé dans `bank_transfers`, comme les autres modules.
  @override
  Future<bool> transfer(BusinessTransferKind kind, int amountMinor) {
    final deposit = kind == BusinessTransferKind.deposit;
    return AccountDao(databaseProvider: _database).transfer(
      fromAccountId: deposit
          ? DatabaseConstants.accountChecking
          : DatabaseConstants.accountBusiness,
      toAccountId: deposit
          ? DatabaseConstants.accountBusiness
          : DatabaseConstants.accountChecking,
      amountMinor: amountMinor,
      kind: kind.name,
    );
  }
}
