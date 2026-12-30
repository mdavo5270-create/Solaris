import 'package:sqflite/sqflite.dart';

/// Database helpers shared by Business modules that own account-backed state.
class BusinessDao {
  const BusinessDao();

  Future<Map<String, Object?>?> holdingState(DatabaseExecutor db) async {
    final rows = await db.query('holding_state', where: 'id = 1', limit: 1);
    return rows.isEmpty ? null : Map<String, Object?>.from(rows.single);
  }

  Future<bool> isHoldingTickerSealed(DatabaseExecutor db, String ticker) async {
    final rows = await db.query(
      'holding_sealed_positions',
      columns: const ['ticker'],
      where: 'ticker = ?',
      whereArgs: [ticker],
      limit: 1,
    );
    return rows.isNotEmpty;
  }
}
