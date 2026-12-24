class DatabaseMigrationV7 {
  static const statements = <String>[
    'ALTER TABLE immo_equipped_badges RENAME TO immo_equipped_badges_legacy',
    '''
CREATE TABLE immo_equipped_badges (
  card_id TEXT NOT NULL REFERENCES immo_cards(card_id) ON DELETE CASCADE,
  badge_id TEXT NOT NULL,
  slot_index INTEGER NOT NULL CHECK (slot_index >= 0),
  PRIMARY KEY (card_id, badge_id),
  UNIQUE (card_id, slot_index)
)''',
    '''
INSERT INTO immo_equipped_badges (card_id, badge_id, slot_index)
SELECT current.card_id, current.badge_id,
       (SELECT COUNT(*) FROM immo_equipped_badges_legacy AS prior
        WHERE prior.card_id = current.card_id AND prior.rowid < current.rowid)
FROM immo_equipped_badges_legacy AS current''',
    'DROP TABLE immo_equipped_badges_legacy',
  ];
}
