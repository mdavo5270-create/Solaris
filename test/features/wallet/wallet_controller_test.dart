import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/database/daos/account_dao.dart';
import 'package:solaris/core/database/database_constants.dart';
import 'package:solaris/features/wallet/models/prestige_card.dart';
import 'package:solaris/features/wallet/state/wallet_controller.dart';

void main() {
  group('WalletController', () {
    test('starts with the Base card selected', () {
      final controller = WalletController(accounts: _FakeAccountDao());

      expect(controller.activeCard.id, 'base');
    });

    test('activating a card updates and persists the selected card', () async {
      final accounts = _FakeAccountDao();
      final controller = WalletController(accounts: accounts);
      var notifications = 0;
      controller.addListener(() => notifications++);

      await controller.activateCard(PrestigeCard.cards[2]);

      expect(controller.activeCard.id, 'gold');
      expect(notifications, 1);
      expect(accounts.activeCardId, 'gold');
    });

    test('initializes the selected card from the persistent profile', () async {
      final accounts = _FakeAccountDao()
        ..activeCardId = 'platinum'
        ..unlockedCardIds = 'base,platinum';
      final controller = WalletController(accounts: accounts);

      await controller.initialize();

      expect(controller.activeCard.id, 'platinum');
      expect(controller.unlockedCardIds, {'base', 'platinum'});
      expect(controller.currentPlayerName, 'Joueur sauvegardé');
      expect(controller.stocksAccountName, 'Compte-titres Solaris');
    });
  });
}

class _FakeAccountDao extends AccountDao {
  String activeCardId = 'base';
  String unlockedCardIds = 'base,silver,gold,platinum,diamond,black';

  @override
  Future<void> saveCardState({
    required String activeCardId,
    required Set<String> unlockedCardIds,
  }) async {
    this.activeCardId = activeCardId;
    this.unlockedCardIds = unlockedCardIds.join(',');
  }

  @override
  Future<Map<String, Object?>> getProfile() async => {
    'active_card_id': activeCardId,
    'unlocked_card_ids': unlockedCardIds,
    'player_name': 'Joueur sauvegardé',
  };

  @override
  Future<Map<String, Object?>?> getAccount(String id) async => {
    'account_number': '123456789012',
    if (id == DatabaseConstants.accountStocks)
      'display_name': 'Compte-titres Solaris',
  };
}
