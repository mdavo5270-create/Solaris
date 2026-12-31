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

    test('activating a card persists the selected card', () async {
      final accounts = _FakeAccountDao();
      final controller = WalletController(accounts: accounts);
      await controller.initialize(
        portfolioMarketValueMinor: BigInt.from(100000000),
      );
      var notifications = 0;
      controller.addListener(() => notifications++);

      await controller.activateCard(PrestigeCard.cards[2]);

      expect(controller.activeCard.id, 'gold');
      expect(notifications, 1);
      expect(accounts.activeCardId, 'gold');
    });

    test('unlocks prestige cards only at their fortune thresholds', () async {
      final accounts = _FakeAccountDao();
      final controller = WalletController(accounts: accounts);
      await controller.initialize();
      expect(controller.unlockedCardIds, {'base'});
      Future<void> refreshFortune() => controller.updateFortune(
        checkingCashMinor: accounts.checkingBalanceMinor,
        stocksCashMinor: accounts.stocksBalanceMinor,
        portfolioMarketValueMinor: BigInt.zero,
      );

      accounts.checkingBalanceMinor = 9999999;
      await refreshFortune();
      expect(controller.unlockedCardIds, {'base'});

      accounts.checkingBalanceMinor = 10000000;
      await refreshFortune();
      expect(controller.unlockedCardIds, {'base', 'silver'});

      accounts.checkingBalanceMinor = 100000000;
      await refreshFortune();
      expect(controller.unlockedCardIds, {'base', 'silver', 'gold'});
      accounts.checkingBalanceMinor = 1000000000;
      await refreshFortune();
      expect(controller.unlockedCardIds, {
        'base',
        'silver',
        'gold',
        'platinum',
      });
      accounts.checkingBalanceMinor = 10000000000;
      await refreshFortune();
      expect(controller.unlockedCardIds, {
        'base',
        'silver',
        'gold',
        'platinum',
        'diamond',
      });
      accounts.checkingBalanceMinor = 100000000000;
      await refreshFortune();
      expect(controller.unlockedCardIds, {
        'base',
        'silver',
        'gold',
        'platinum',
        'diamond',
        'black',
      });
      await controller.activateCard(PrestigeCard.cards[2]);

      accounts.checkingBalanceMinor = 0;
      await refreshFortune();
      expect(controller.unlockedCardIds, {
        'base',
        'silver',
        'gold',
        'platinum',
        'diamond',
        'black',
      });
      expect(controller.activeCard.id, 'gold');
      expect(accounts.activeCardId, 'gold');
    });

    test(
      'refreshing fortune uses live provider balances without SQLite reads',
      () async {
        final accounts = _FakeAccountDao();
        final controller = WalletController(accounts: accounts);
        await controller.initialize();
        final readsAfterInitialization = accounts.accountReads;

        await controller.updateFortune(
          checkingCashMinor: 10000000,
          stocksCashMinor: 25000000,
          portfolioMarketValueMinor: BigInt.from(75000000),
        );

        expect(accounts.accountReads, readsAfterInitialization);
        expect(controller.unlockedCardIds, {'base', 'silver', 'gold'});
      },
    );

    test(
      'uses the complete fortune provider when checking card thresholds',
      () async {
        final accounts = _FakeAccountDao()..checkingBalanceMinor = 1;
        final controller = WalletController(
          accounts: accounts,
          totalFortuneProvider: () async => BigInt.from(10000000),
        );

        await controller.initialize();

        expect(controller.fortuneMinor, BigInt.from(10000000));
        expect(controller.unlockedCardIds, {'base', 'silver'});
      },
    );

    test(
      'restores earned cards and reads Compte Titres details from SQLite',
      () async {
        final accounts = _FakeAccountDao()
          ..activeCardId = 'platinum'
          ..unlockedCardIds = 'base,platinum'
          ..checkingBalanceMinor = 1000000000;
        final controller = WalletController(accounts: accounts);

        await controller.initialize();

        expect(controller.activeCard.id, 'platinum');
        expect(controller.unlockedCardIds, {
          'base',
          'silver',
          'gold',
          'platinum',
        });
        expect(controller.currentPlayerName, 'Joueur sauvegardé');
        expect(controller.stocksAccountName, 'Compte Titres');
        expect(controller.stocksAccountNumber, '123456785087');
        expect(accounts.unlockedCardIds, 'base,silver,gold,platinum');
      },
    );
  });
}

class _FakeAccountDao extends AccountDao {
  String activeCardId = 'base';
  String unlockedCardIds = 'base';
  int checkingBalanceMinor = 0;
  int stocksBalanceMinor = 0;
  int accountReads = 0;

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
  Future<Map<String, Object?>?> getAccount(String id) async {
    accountReads++;
    return {
      'account_number': '123456785087',
      'balance_minor': id == DatabaseConstants.accountChecking
          ? checkingBalanceMinor
          : stocksBalanceMinor,
    };
  }
}
