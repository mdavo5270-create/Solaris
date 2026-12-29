/// Bourse v2 : état de microstructure, ordres, macro et journal d'événements.
/// N'ajoute que des colonnes (avec valeurs par défaut) et des tables : les
/// données existantes sont conservées. Les 40 nouvelles actions sont insérées
/// au démarrage par `initializeMarket`.
class DatabaseMigrationV13 {
  static const statements = <String>[
    '''ALTER TABLE market_state ADD COLUMN fundamental_price_minor INTEGER NOT NULL DEFAULT 0''',
    '''ALTER TABLE market_state ADD COLUMN ema_fast_x100 INTEGER NOT NULL DEFAULT 0''',
    '''ALTER TABLE market_state ADD COLUMN ema_slow_x100 INTEGER NOT NULL DEFAULT 0''',
    '''ALTER TABLE market_state ADD COLUMN shock_bps INTEGER NOT NULL DEFAULT 0''',
    '''ALTER TABLE market_state ADD COLUMN session_volatility_bps INTEGER NOT NULL DEFAULT 0''',
    '''ALTER TABLE market_state ADD COLUMN dividend_yield_bps INTEGER NOT NULL DEFAULT -1''',
    '''ALTER TABLE market_state ADD COLUMN eps_minor INTEGER NOT NULL DEFAULT 0''',
    '''ALTER TABLE market_state ADD COLUMN consumed_buy INTEGER NOT NULL DEFAULT 0''',
    '''ALTER TABLE market_state ADD COLUMN consumed_sell INTEGER NOT NULL DEFAULT 0''',
    '''CREATE TABLE stock_orders (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  ticker TEXT NOT NULL,
  side TEXT NOT NULL CHECK (side IN ('buy', 'sell')),
  order_type TEXT NOT NULL CHECK (order_type IN ('market', 'limit', 'stop_loss', 'take_profit')),
  tif TEXT NOT NULL CHECK (tif IN ('GTC', 'DAY')),
  status TEXT NOT NULL CHECK (status IN ('pending', 'partial', 'filled', 'cancelled', 'expired', 'rejected')),
  qty_total INTEGER NOT NULL CHECK (qty_total > 0),
  qty_filled INTEGER NOT NULL DEFAULT 0 CHECK (qty_filled >= 0 AND qty_filled <= qty_total),
  limit_price_minor INTEGER,
  stop_price_minor INTEGER,
  reserved_cash_minor INTEGER NOT NULL DEFAULT 0 CHECK (reserved_cash_minor >= 0),
  reserved_shares INTEGER NOT NULL DEFAULT 0 CHECK (reserved_shares >= 0),
  filled_gross_minor INTEGER NOT NULL DEFAULT 0,
  filled_fees_minor INTEGER NOT NULL DEFAULT 0,
  created_tick INTEGER NOT NULL,
  expires_tick INTEGER,
  updated_at_ms INTEGER NOT NULL,
  fail_reason TEXT
)''',
    '''CREATE INDEX idx_stock_orders_status ON stock_orders(status, ticker)''',
    '''CREATE TABLE stock_macro_state (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  regime TEXT NOT NULL,
  policy_rate_bps INTEGER NOT NULL,
  inflation_bps INTEGER NOT NULL,
  sentiment_bps INTEGER NOT NULL,
  seed INTEGER NOT NULL,
  tick INTEGER NOT NULL,
  updated_at_ms INTEGER NOT NULL
)''',
    '''CREATE TABLE stock_events_ledger (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  tick INTEGER NOT NULL,
  ticker TEXT,
  sector_group TEXT,
  event_type TEXT NOT NULL,
  severity_bps INTEGER NOT NULL,
  title TEXT NOT NULL,
  summary TEXT NOT NULL,
  created_at_ms INTEGER NOT NULL
)''',
    '''CREATE INDEX idx_stock_events_ticker ON stock_events_ledger(ticker, tick)''',
    '''CREATE TRIGGER stock_events_ledger_no_update BEFORE UPDATE ON stock_events_ledger BEGIN SELECT RAISE(ABORT, 'stock_events_ledger is append-only'); END''',
    '''CREATE TRIGGER stock_events_ledger_no_delete BEFORE DELETE ON stock_events_ledger BEGIN SELECT RAISE(ABORT, 'stock_events_ledger is append-only'); END''',
  ];
}
