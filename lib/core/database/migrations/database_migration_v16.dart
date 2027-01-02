class DatabaseMigrationV16 {
  static const statements = <String>[
    'ALTER TABLE stock_ledger ADD COLUMN credited_minor INTEGER',
    'ALTER TABLE stock_ledger ADD COLUMN capped_minor INTEGER NOT NULL DEFAULT 0',
    'ALTER TABLE property_ledger ADD COLUMN credited_minor INTEGER',
    'ALTER TABLE property_ledger ADD COLUMN capped_minor INTEGER NOT NULL DEFAULT 0',
    'ALTER TABLE rent_ledger ADD COLUMN capped_minor INTEGER NOT NULL DEFAULT 0',
    'ALTER TABLE stock_dividend_ledger ADD COLUMN capped_minor INTEGER NOT NULL DEFAULT 0',
    'DROP TRIGGER IF EXISTS stock_events_ledger_no_delete',
    '''CREATE TRIGGER stock_events_ledger_retention AFTER INSERT ON stock_events_ledger
BEGIN
  DELETE FROM stock_events_ledger
  WHERE id NOT IN (
    SELECT id FROM stock_events_ledger
    ORDER BY id DESC
    LIMIT 500
  );
END''',
    '''CREATE TRIGGER stock_orders_retention AFTER INSERT ON stock_orders
BEGIN
  DELETE FROM stock_orders
  WHERE status IN ('filled', 'cancelled', 'expired', 'rejected')
    AND id NOT IN (
      SELECT id FROM stock_orders
      WHERE status IN ('filled', 'cancelled', 'expired', 'rejected')
      ORDER BY id DESC
      LIMIT 1000
    );
END''',
  ];
}
