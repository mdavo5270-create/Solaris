CREATE TABLE bank_accounts (
  id TEXT PRIMARY KEY,
  balance_minor INTEGER NOT NULL
);
CREATE TABLE stock_ledger (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  ticker TEXT NOT NULL,
  quantity INTEGER NOT NULL,
  price_minor INTEGER NOT NULL,
  fees_minor INTEGER NOT NULL,
  side TEXT NOT NULL,
  created_at INTEGER NOT NULL
);