import '../../../../core/database/app_database.dart';

class RebuiltPosition {
  const RebuiltPosition({
    required this.ticker,
    required this.quantity,
    required this.averageCostMinor,
  });

  final String ticker;
  final int quantity;
  final int averageCostMinor;
}

class LedgerRebuilder {
  Future<List<RebuiltPosition>> rebuild() async {
    final db = await AppDatabase.instance;
    final rows = await db.query('stock_ledger', orderBy: 'id ASC');
    final quantities = <String, int>{};
    final averageCosts = <String, int>{};
    for (final row in rows) {
      final ticker = row['ticker'] as String;
      final quantity = row['quantity'] as int;
      final priceMinor = row['price_minor'] as int;
      final feesMinor = row['fees_minor'] as int;
      final side = row['side'] as String;
      final previousQuantity = quantities[ticker] ?? 0;
      if (side == 'buy') {
        final previousCost = averageCosts[ticker] ?? 0;
        final totalQuantity = previousQuantity + quantity;
        averageCosts[ticker] = totalQuantity == 0
            ? 0
            : ((previousCost * previousQuantity) +
                      (priceMinor * quantity) +
                      feesMinor) ~/
                  totalQuantity;
        quantities[ticker] = totalQuantity;
      } else {
        final remaining = previousQuantity - quantity;
        quantities[ticker] = remaining > 0 ? remaining : 0;
        if (remaining <= 0) {
          averageCosts.remove(ticker);
          quantities.remove(ticker);
        }
      }
    }
    return [
      for (final entry in quantities.entries)
        if (entry.value > 0)
          RebuiltPosition(
            ticker: entry.key,
            quantity: entry.value,
            averageCostMinor: averageCosts[entry.key] ?? 0,
          ),
    ];
  }

  Future<void> rebuildAndPersist() async {
    final positions = await rebuild();
    final db = await AppDatabase.instance;
    await db.transaction((txn) async {
      await txn.delete('stock_positions');
      final batch = txn.batch();
      for (final position in positions) {
        batch.insert('stock_positions', {
          'ticker': position.ticker,
          'quantity': position.quantity,
          'average_cost_minor': position.averageCostMinor,
        });
      }
      await batch.commit(noResult: true);
    });
  }
}
