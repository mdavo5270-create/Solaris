class DatabaseMigrationV5 {
  static const statements = <String>[
    "INSERT OR IGNORE INTO bank_accounts (id, balance_minor, account_type, display_name, account_number, created_at) VALUES ('acc_immo', 0, 'immo', 'Compte immobilier', printf('%012d', abs(random() % 1000000000000)), CAST(strftime('%s', 'now') AS INTEGER) * 1000)",
    'CREATE TABLE property_catalog (id TEXT PRIMARY KEY, rank INTEGER NOT NULL, tier INTEGER NOT NULL, name TEXT NOT NULL, district TEXT NOT NULL, city TEXT NOT NULL, price_minor INTEGER NOT NULL CHECK (price_minor > 0))',
    'CREATE TABLE owned_properties (property_id TEXT PRIMARY KEY REFERENCES property_catalog(id), purchase_price_minor INTEGER NOT NULL CHECK (purchase_price_minor > 0), purchased_at INTEGER NOT NULL, rent_anchor_at INTEGER NOT NULL)',
    'CREATE TABLE property_upgrades (property_id TEXT NOT NULL REFERENCES owned_properties(property_id) ON DELETE CASCADE, upgrade_id TEXT NOT NULL, cost_minor INTEGER NOT NULL, done_at INTEGER NOT NULL, PRIMARY KEY (property_id, upgrade_id))',
    'CREATE TABLE property_favorites (property_id TEXT PRIMARY KEY REFERENCES property_catalog(id))',
    'CREATE TABLE property_ledger (id INTEGER PRIMARY KEY AUTOINCREMENT, property_id TEXT NOT NULL, kind TEXT NOT NULL CHECK (kind IN (\'buy\', \'upgrade\', \'sell\')), upgrade_id TEXT, amount_minor INTEGER NOT NULL, created_at INTEGER NOT NULL)',
    'CREATE TABLE rent_ledger (id INTEGER PRIMARY KEY AUTOINCREMENT, property_id TEXT NOT NULL, periods INTEGER NOT NULL CHECK (periods > 0), rent_per_period_minor INTEGER NOT NULL, amount_minor INTEGER NOT NULL, paid_at INTEGER NOT NULL)',
    'CREATE TABLE immo_profile (id INTEGER PRIMARY KEY CHECK (id = 1), selected_card_id TEXT NOT NULL, unlocked_badges TEXT NOT NULL, last_seen_at INTEGER NOT NULL)',
    'CREATE TABLE immo_cards (card_id TEXT PRIMARY KEY, card_number TEXT NOT NULL CHECK (length(card_number) = 16))',
    "CREATE TRIGGER property_ledger_no_update BEFORE UPDATE ON property_ledger BEGIN SELECT RAISE(ABORT, 'property_ledger is append-only'); END",
    "CREATE TRIGGER property_ledger_no_delete BEFORE DELETE ON property_ledger BEGIN SELECT RAISE(ABORT, 'property_ledger is append-only'); END",
    "CREATE TRIGGER rent_ledger_no_update BEFORE UPDATE ON rent_ledger BEGIN SELECT RAISE(ABORT, 'rent_ledger is append-only'); END",
    "CREATE TRIGGER rent_ledger_no_delete BEFORE DELETE ON rent_ledger BEGIN SELECT RAISE(ABORT, 'rent_ledger is append-only'); END",
  ];
}
