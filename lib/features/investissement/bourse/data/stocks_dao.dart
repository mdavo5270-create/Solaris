import 'package:sqflite/sqflite.dart';

import '../../../../core/database/app_database.dart';
import '../catalog/stock_definition.dart';
import '../contracts/stocks_api.dart';
import '../contracts/stocks_repository.dart';

class StocksDao {
  Future<Database> get _db => AppDatabase.instance;

  Future<int> getCashMinor(String accountId) async {
    final db = await _db;
    final rows = await db.query(
      'bank_accounts',
      columns: const ['balance_minor'],
      where: 'id = ?',
      whereArgs: [accountId],
    );
    if (rows.isEmpty) return 0;
    return rows.first['balance_minor'] as int;
  }

  Future<void> setMarketPrices(Map<String, int> prices) async {
    if (prices.isEmpty) return;
    final db = await _db;
    await db.transaction((txn) async {
      final batch = txn.batch();
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final entry in prices.entries) {
        batch.update(
          'market_state',
          {'price_minor': entry.value, 'updated_at': now},
          where: 'ticker = ?',
          whereArgs: [entry.key],
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<bool> transfer(
    String fromAccountId,
    String toAccountId,
    int amountMinor,
  ) async {
    if (amountMinor <= 0) return false;
    final db = await _db;
    return db.transaction((txn) async {
      final from = await txn.query(
        'bank_accounts',
        columns: const ['balance_minor'],
        where: 'id = ?',
        whereArgs: [fromAccountId],
      );
      if (from.isEmpty) return false;
      final balance = from.first['balance_minor'] as int;
      if (balance < amountMinor) return false;
      await txn.update(
        'bank_accounts',
        {'balance_minor': balance - amountMinor},
        where: 'id = ?',
        whereArgs: [fromAccountId],
      );
      await txn.rawUpdate(
        'UPDATE bank_accounts SET balance_minor = balance_minor + ? WHERE id = ?',
        [amountMinor, toAccountId],
      );
      return true;
    });
  }

  Future<void> creditAndAppendDividends(List<DividendCredit> amounts) async {
    final credits = amounts.where((entry) => entry.amountMinor > 0).toList();
    if (credits.isEmpty) return;
    final db = await _db;
    await db.transaction((txn) async {
      final total = credits.fold<int>(
        0,
        (sum, entry) => sum + entry.amountMinor,
      );
      await txn.rawUpdate(
        'UPDATE bank_accounts SET balance_minor = balance_minor + ? WHERE id = ?',
        [total, 'acc_stocks'],
      );
      final batch = txn.batch();
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final entry in credits) {
        batch.insert('stock_dividend_ledger', {
          'ticker': entry.ticker,
          'amount_minor': entry.amountMinor,
          'created_at': now,
        });
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<Map<String, Object?>>> getPositionRows() async {
    final db = await _db;
    final rows = await db.query('stock_positions');
    return rows.map(Map<String, Object?>.from).toList(growable: false);
  }

  Future<bool> debitAccount(String accountId, int amountMinor) async {
    if (amountMinor <= 0) return false;
    final db = await _db;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'bank_accounts',
        columns: const ['balance_minor'],
        where: 'id = ?',
        whereArgs: [accountId],
      );
      if (rows.isEmpty) return false;
      final balance = rows.first['balance_minor'] as int;
      if (balance < amountMinor) return false;
      await txn.update(
        'bank_accounts',
        {'balance_minor': balance - amountMinor},
        where: 'id = ?',
        whereArgs: [accountId],
      );
      return true;
    });
  }

  Future<void> creditAccount(String accountId, int amountMinor) async {
    if (amountMinor <= 0) return;
    final db = await _db;
    await db.rawUpdate(
      'UPDATE bank_accounts SET balance_minor = balance_minor + ? WHERE id = ?',
      [amountMinor, accountId],
    );
  }

  Future<void> appendDividend(String ticker, int amountMinor) async {
    final db = await _db;
    await db.insert('stock_dividend_ledger', {
      'ticker': ticker,
      'amount_minor': amountMinor,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<int> getPriceMinor(String ticker) async {
    final db = await _db;
    final rows = await db.query(
      'market_state',
      columns: const ['price_minor'],
      where: 'ticker = ?',
      whereArgs: [ticker],
    );
    return rows.isEmpty ? 0 : rows.first['price_minor'] as int;
  }

  Future<Map<String, int>> getMarketPrices(
    List<StockDefinition> catalog,
  ) async {
    final db = await _db;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final stock in catalog) {
        batch.insert(
          'market_state',
          {
            'ticker': stock.ticker,
            'price_minor': stock.initialPriceMinor,
            'tick': 0,
            'seed': 0,
            'updated_at': DateTime.now().millisecondsSinceEpoch,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      await batch.commit(noResult: true);
    });
    final rows = await db.query(
      'market_state',
      columns: const ['ticker', 'price_minor'],
    );
    return {
      for (final row in rows)
        row['ticker'] as String: row['price_minor'] as int,
    };
  }

  Future<void> setPriceMinor(String ticker, int priceMinor) async {
    final db = await _db;
    await db.insert(
      'market_state',
      {'ticker': ticker, 'price_minor': priceMinor, 'tick': 0, 'seed': 0,
       'updated_at': DateTime.now().millisecondsSinceEpoch},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, Object?>?> getPositionRow(String ticker) async {
    final db = await _db;
    final rows = await db.query(
      'stock_positions',
      where: 'ticker = ?',
      whereArgs: [ticker],
    );
    if (rows.isEmpty) return null;
    return Map<String, Object?>.from(rows.first);
  }

  Future<void> savePosition(
    String ticker,
    int quantity,
    int averageCostMinor,
  ) async {
    final db = await _db;
    if (quantity <= 0) {
      await db.delete(
        'stock_positions',
        where: 'ticker = ?',
        whereArgs: [ticker],
      );
      return;
    }
    await db.insert(
      'stock_positions',
      {
        'ticker': ticker,
        'quantity': quantity,
        'average_cost_minor': averageCostMinor,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> appendLedger({
    required String ticker,
    required int quantity,
    required int priceMinor,
    required int feesMinor,
    required OrderSide side,
  }) async {
    final db = await _db;
    await db.insert('stock_ledger', {
      'ticker': ticker,
      'quantity': quantity,
      'price_minor': priceMinor,
      'fees_minor': feesMinor,
      'side': side.name,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }
}
