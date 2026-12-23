class DatabaseMigrationV1 {
  static const statements = <String>[
    'CREATE TABLE bank_accounts (id TEXT PRIMARY KEY, balance_minor INTEGER NOT NULL)',
    'CREATE TABLE stock_ledger (id INTEGER PRIMARY KEY AUTOINCREMENT, ticker TEXT NOT NULL, quantity INTEGER NOT NULL, price_minor INTEGER NOT NULL, fees_minor INTEGER NOT NULL, side TEXT NOT NULL, created_at INTEGER NOT NULL)',
    'CREATE TABLE stock_dividend_ledger (id INTEGER PRIMARY KEY AUTOINCREMENT, ticker TEXT NOT NULL, amount_minor INTEGER NOT NULL, created_at INTEGER NOT NULL)',
    'CREATE TABLE stock_positions (ticker TEXT PRIMARY KEY, quantity INTEGER NOT NULL, average_cost_minor INTEGER NOT NULL)',
    'CREATE TABLE market_state (ticker TEXT PRIMARY KEY, price_minor INTEGER NOT NULL, tick INTEGER NOT NULL, seed INTEGER NOT NULL, updated_at INTEGER NOT NULL)',
    'CREATE TABLE candles (ticker TEXT NOT NULL, tick INTEGER NOT NULL, open_minor INTEGER NOT NULL, high_minor INTEGER NOT NULL, low_minor INTEGER NOT NULL, close_minor INTEGER NOT NULL, volume INTEGER NOT NULL, PRIMARY KEY (ticker, tick))',
    'CREATE INDEX idx_stock_ledger_created_at ON stock_ledger(created_at)',
  ];
}
