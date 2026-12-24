class DatabaseMigrationV6 {
  static const statements = <String>[
    '''
CREATE TABLE immo_equipped_badges (
  card_id TEXT NOT NULL REFERENCES immo_cards(card_id) ON DELETE CASCADE,
  badge_id TEXT NOT NULL,
  PRIMARY KEY (card_id, badge_id)
)''',
  ];
}
