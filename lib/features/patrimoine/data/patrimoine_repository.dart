import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_constants.dart';
import '../../../core/engine/account_balance_events.dart';
import '../rules/patrimoine_rules.dart';
import 'models/patrimoine_models.dart';

abstract interface class PatrimoineStore {
  Future<PatrimoineSnapshot> read();
  Future<PurchaseResult> buy(CatalogItem item);
  Future<SaleResult> sell(String ownedItemId);
}

class PatrimoineRepository implements PatrimoineStore {
  PatrimoineRepository({Future<Database> Function()? databaseProvider})
    : _databaseProvider = databaseProvider ?? (() => AppDatabase.instance);

  final Future<Database> Function() _databaseProvider;
  final Random _random = Random.secure();

  String _newId() =>
      '${DateTime.now().microsecondsSinceEpoch.toRadixString(16)}-'
      '${_random.nextInt(0x7fffffff).toRadixString(16)}-'
      '${_random.nextInt(0x7fffffff).toRadixString(16)}';

  @override
  Future<PatrimoineSnapshot> read() async {
    final db = await _databaseProvider();
    return db.transaction((txn) async {
      final rows = await txn.query(
        'patrimoine_owned_items',
        where: 'sold_at IS NULL',
        orderBy: 'purchased_at DESC, id DESC',
      );
      return PatrimoineSnapshot(
        balanceCents: await _balance(txn),
        owned: List.unmodifiable(rows.map(OwnedItem.fromRow)),
      );
    });
  }

  @override
  Future<PurchaseResult> buy(CatalogItem item) async {
    final db = await _databaseProvider();
    final result = await db.transaction((txn) async {
      final kind = item.category.kind;
      var alreadyOwned = false;
      if (kind == PatrimoineKind.collection) {
        final rows = await txn.query(
          'patrimoine_owned_items',
          columns: const ['id'],
          where: 'item_id = ? AND sold_at IS NULL',
          whereArgs: [item.id],
          limit: 1,
        );
        alreadyOwned = rows.isNotEmpty;
      }
      final check = PatrimoineRules.checkPurchase(
        balanceCents: await _balance(txn),
        priceCents: item.priceCents,
        kind: kind,
        alreadyOwned: alreadyOwned,
      );
      if (check != PurchaseResult.success) return check;

      final debited = await txn.rawUpdate(
        'UPDATE bank_accounts SET balance_minor = balance_minor - ? '
        'WHERE id = ? AND balance_minor >= ?',
        [item.priceCents, DatabaseConstants.accountChecking, item.priceCents],
      );
      if (debited != 1) return PurchaseResult.insufficientFunds;

      final ownedId = _newId();
      final now = DateTime.now().millisecondsSinceEpoch;
      await txn.insert('patrimoine_owned_items', {
        'id': ownedId,
        'item_id': item.id,
        'category': item.category.key,
        'kind': kind.name,
        'purchase_price_cents': item.priceCents,
        'purchased_at': now,
      });
      await _record(txn, item.id, ownedId, 'BUY', item.priceCents, now);
      return PurchaseResult.success;
    });
    if (result == PurchaseResult.success) AccountBalanceEvents.notify();
    return result;
  }

  @override
  Future<SaleResult> sell(String ownedItemId) async {
    final db = await _databaseProvider();
    final result = await db.transaction((txn) async {
      final rows = await txn.query(
        'patrimoine_owned_items',
        where: 'id = ? AND sold_at IS NULL',
        whereArgs: [ownedItemId],
        limit: 1,
      );
      if (rows.isEmpty) return SaleResult.notOwned;
      final owned = OwnedItem.fromRow(rows.single);
      final amount = PatrimoineRules.resaleValueCents(
        owned.purchasePriceCents,
        owned.category.kind,
      );
      final now = DateTime.now().millisecondsSinceEpoch;
      final sold = await txn.update(
        'patrimoine_owned_items',
        {'sold_at': now, 'sale_price_cents': amount},
        where: 'id = ? AND sold_at IS NULL',
        whereArgs: [ownedItemId],
      );
      if (sold != 1) return SaleResult.notOwned;
      final credited = await txn.rawUpdate(
        'UPDATE bank_accounts SET balance_minor = balance_minor + ? WHERE id = ?',
        [amount, DatabaseConstants.accountChecking],
      );
      // Lever une erreur annule toute la transaction.
      if (credited != 1) throw StateError('Compte courant introuvable');
      await _record(txn, owned.itemId, owned.id, 'SELL', amount, now);
      return SaleResult.success;
    });
    if (result == SaleResult.success) AccountBalanceEvents.notify();
    return result;
  }

  Future<int> _balance(DatabaseExecutor db) async {
    final rows = await db.query(
      'bank_accounts',
      columns: const ['balance_minor'],
      where: 'id = ?',
      whereArgs: [DatabaseConstants.accountChecking],
    );
    return rows.isEmpty ? 0 : rows.single['balance_minor']! as int;
  }

  Future<void> _record(
    DatabaseExecutor db,
    String itemId,
    String ownedId,
    String type,
    int amount,
    int now,
  ) async {
    await db.insert('patrimoine_ledger', {
      'id': _newId(),
      'item_id': itemId,
      'owned_item_id': ownedId,
      'event_type': type,
      'amount_cents': amount,
      'balance_after_cents': await _balance(db),
      'created_at': now,
    });
  }
}
