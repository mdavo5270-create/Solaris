class DatabaseMigrationV8 {
  static const statements = <String>[
    '''
CREATE TABLE crypto_catalog_state (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  catalog_version INTEGER NOT NULL CHECK (catalog_version >= 0)
)''',
  ];
}
