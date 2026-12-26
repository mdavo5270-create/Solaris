/// Module Business. N'ajoute que de nouvelles lignes et tables : aucune donnée
/// existante n'est modifiée.
class DatabaseMigrationV11 {
  static const statements = <String>[
    // Le type, le nom et le numéro unique sont complétés par InitialData,
    // comme pour les autres comptes.
    "INSERT OR IGNORE INTO bank_accounts (id, balance_minor) VALUES ('acc_business', 0)",
    'CREATE TABLE business_state (id INTEGER PRIMARY KEY CHECK (id = 1), slots_owned INTEGER NOT NULL CHECK (slots_owned >= 3))',
    'INSERT INTO business_state (id, slots_owned) VALUES (1, 3)',
    'CREATE TABLE business_slot_ledger (id INTEGER PRIMARY KEY AUTOINCREMENT, slot_number INTEGER NOT NULL UNIQUE, amount_minor INTEGER NOT NULL CHECK (amount_minor > 0), balance_after_minor INTEGER NOT NULL CHECK (balance_after_minor >= 0), created_at INTEGER NOT NULL)',
    "CREATE TRIGGER business_slot_ledger_no_update BEFORE UPDATE ON business_slot_ledger BEGIN SELECT RAISE(ABORT, 'business_slot_ledger is append-only'); END",
    "CREATE TRIGGER business_slot_ledger_no_delete BEFORE DELETE ON business_slot_ledger BEGIN SELECT RAISE(ABORT, 'business_slot_ledger is append-only'); END",
  ];
}
