import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/database/daos/account_dao.dart';
import 'package:solaris/features/wallet/models/prestige_card.dart';
import 'package:solaris/features/wallet/rules/wallet_card_rules.dart';
import 'package:solaris/features/wallet/state/wallet_controller.dart';
import 'package:solaris/features/wallet/ui/wallet_cards_screen.dart';
import 'package:solaris/features/wallet/ui/wallet_widgets.dart';

void main() {
  test(
    'card earnings stop at the current cap; the final card is unlimited',
    () {
      expect(walletCardEarningsCapMinor('base'), 10000000);
      expect(
        allowedEarningsMinor(
          balanceMinor: 9999900,
          earningsMinor: 1000,
          capMinor: walletCardEarningsCapMinor('base'),
        ),
        100,
      );
      expect(
        allowedEarningsMinor(
          balanceMinor: 10000000,
          earningsMinor: 100,
          capMinor: walletCardEarningsCapMinor('base'),
        ),
        0,
      );
      expect(walletCardEarningsCapMinor('black'), isNull);
    },
  );

  testWidgets('a card can be activated from its detail screen', (tester) async {
    final controller = WalletController(accounts: _FakeAccountDao());
    await controller.initialize(
      portfolioMarketValueMinor: BigInt.from(1000000000),
    );
    expect(controller.unlockedCardIds, contains('gold'));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WalletCardsScreen(
            controller: controller,
            balanceMinor: 100000000,
            onBack: () {},
          ),
        ),
      ),
    );

    await tester.scrollUntilVisible(
      find.text('Carte Gold'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Carte Gold').last);
    await tester.pumpAndSettle();
    expect(find.byType(WalletCardDetailScreen), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Utiliser la carte'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Utiliser la carte'));
    await tester.pumpAndSettle();

    expect(controller.activeCard.id, 'gold');
  });

  testWidgets('locked cards remain visible and show their unlock condition', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = WalletController(accounts: _FakeAccountDao());
    await controller.initialize(portfolioMarketValueMinor: BigInt.zero);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WalletCardsScreen(
            controller: controller,
            balanceMinor: 0,
            onBack: () {},
          ),
        ),
      ),
    );

    expect(find.text('Carte Base'), findsOneWidget);
    expect(find.text('Carte Silver'), findsOneWidget);
    expect(find.text('Carte Gold'), findsOneWidget);
    expect(find.text('Carte Black de luxe'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline_rounded), findsWidgets);

    await tester.scrollUntilVisible(
      find.text('Carte Black de luxe'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Carte Black de luxe'));
    await tester.pumpAndSettle();
    expect(find.byType(WalletCardDetailScreen), findsOneWidget);
    expect(find.text('Condition de déblocage'), findsOneWidget);
    expect(find.textContaining('Fortune totale requise'), findsOneWidget);
    expect(find.text('Plafond des gains'), findsOneWidget);
    expect(find.text('Utiliser la carte'), findsNothing);
  });

  testWidgets('card number is visible only after flipping the card', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              child: WalletCardVisual(
                card: PrestigeCard.cards.first,
                balanceMinor: 100000,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('0000 0000 0000 3264'), findsNothing);
    await tester.tap(find.byTooltip('Afficher le numéro de carte'));
    await tester.pumpAndSettle();
    expect(find.text('NUMÉRO DE CARTE'), findsOneWidget);
    expect(find.text('0000 0000 0000 3264'), findsOneWidget);

    await tester.tap(find.byTooltip('Masquer le numéro de carte'));
    await tester.pumpAndSettle();
    expect(find.text('0000 0000 0000 3264'), findsNothing);
  });
}

class _FakeAccountDao extends AccountDao {
  @override
  Future<Map<String, Object?>> getProfile() async => {
    'active_card_id': 'base',
    'unlocked_card_ids': 'base',
    'player_name': 'Joueur',
  };

  @override
  Future<Map<String, Object?>?> getAccount(String id) async => {
    'account_number': '123456785087',
    'balance_minor': 0,
  };

  @override
  Future<void> saveCardState({
    required String activeCardId,
    required Set<String> unlockedCardIds,
  }) async {}
}
