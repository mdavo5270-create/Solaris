import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/wallet/models/prestige_card.dart';
import 'package:solaris/features/wallet/state/wallet_controller.dart';

void main() {
  group('WalletController', () {
    test('starts with the Base card selected', () {
      final controller = WalletController();

      expect(controller.activeCard.id, 'base');
    });

    test('activating a card updates the selected card', () {
      final controller = WalletController();
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.activateCard(PrestigeCard.cards[2]);

      expect(controller.activeCard.id, 'gold');
      expect(notifications, 1);
    });
  });
}
