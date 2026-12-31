class DatabaseMigrationV16 {
  static const statements = <String>[
    'ALTER TABLE stock_ledger ADD COLUMN credited_minor INTEGER',
    'ALTER TABLE stock_ledger ADD COLUMN capped_minor INTEGER NOT NULL DEFAULT 0',
    'ALTER TABLE property_ledger ADD COLUMN credited_minor INTEGER',
    'ALTER TABLE property_ledger ADD COLUMN capped_minor INTEGER NOT NULL DEFAULT 0',
    'ALTER TABLE rent_ledger ADD COLUMN capped_minor INTEGER NOT NULL DEFAULT 0',
    'ALTER TABLE stock_dividend_ledger ADD COLUMN capped_minor INTEGER NOT NULL DEFAULT 0',
  ];
}
