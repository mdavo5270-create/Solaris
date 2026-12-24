class DatabaseMigrationV9 {
  static const statements = <String>[
    'ALTER TABLE property_upgrades RENAME TO property_upgrades_legacy',
    '''
CREATE TABLE property_upgrades (
  property_id TEXT NOT NULL REFERENCES property_catalog(id) ON DELETE CASCADE,
  upgrade_id TEXT NOT NULL,
  cost_minor INTEGER NOT NULL,
  done_at INTEGER NOT NULL,
  PRIMARY KEY (property_id, upgrade_id)
)''',
    '''
INSERT INTO property_upgrades (property_id, upgrade_id, cost_minor, done_at)
SELECT property_id, upgrade_id, cost_minor, done_at
FROM property_upgrades_legacy''',
    'DROP TABLE property_upgrades_legacy',
  ];
}
