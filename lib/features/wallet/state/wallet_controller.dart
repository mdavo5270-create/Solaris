import 'package:flutter/foundation.dart';

import '../models/prestige_card.dart';

class WalletController extends ChangeNotifier {
  WalletController() : _activeCardId = 'base';

  static const playerName = '[Nom Prénom du joueur]';
  static const accountNumber = '5087';

  String _activeCardId;

  PrestigeCard get activeCard =>
      PrestigeCard.cards.firstWhere((card) => card.id == _activeCardId);

  void activateCard(PrestigeCard card) {
    if (_activeCardId == card.id) return;
    _activeCardId = card.id;
    notifyListeners();
  }
}
