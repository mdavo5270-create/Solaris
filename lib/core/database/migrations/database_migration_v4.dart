class DatabaseMigrationV4 {
  static const statements = <String>[
    '''
CREATE TABLE IF NOT EXISTS stock_favorites (
  ticker TEXT PRIMARY KEY NOT NULL,
  created_at INTEGER NOT NULL
)''',
  ];
}
