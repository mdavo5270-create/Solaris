import 'package:flutter/foundation.dart';

import '../../../core/database/daos/account_dao.dart';
import '../../../core/database/database_constants.dart';
import '../models/prestige_card.dart';

class WalletController extends ChangeNotifier {
  WalletController({AccountDao? accounts})
    : _accounts = accounts ?? AccountDao(),
      _activeCardId = 'base';

  static const playerName = '[Nom Prénom du joueur]';
  static const accountNumber = '5087';

  final AccountDao _accounts;
  String _activeCardId;
  Set<String> _unlockedCardIds = {
    for (final card in PrestigeCard.cards) card.id,
  };
  String _playerName = playerName;
  String _checkingAccountNumber = accountNumber;
  String _stocksAccountName = 'Compte titres';
  bool _initialized = false;

  PrestigeCard get activeCard =>
      PrestigeCard.cards.firstWhere((card) => card.id == _activeCardId);
  Set<String> get unlockedCardIds => Set.unmodifiable(_unlockedCardIds);
  String get currentPlayerName => _playerName;
  String get checkingAccountNumber => _checkingAccountNumber;
  String get stocksAccountName => _stocksAccountName;
  bool get initialized => _initialized;

  Future<void> initialize() async {
    final profile = await _accounts.getProfile();
    final account = await _accounts.getAccount(
      DatabaseConstants.accountChecking,
    );
    final stocksAccount = await _accounts.getAccount(
      DatabaseConstants.accountStocks,
    );
    final activeId = profile['active_card_id'] as String;
    final storedUnlocks = (profile['unlocked_card_ids'] as String)
        .split(',')
        .where((id) => PrestigeCard.cards.any((card) => card.id == id))
        .toSet();
    if (storedUnlocks.isEmpty) {
      storedUnlocks.add('base');
    }
    final validActiveId = storedUnlocks.contains(activeId) ? activeId : 'base';
    if (!storedUnlocks.contains(validActiveId)) {
      storedUnlocks.add(validActiveId);
    }
    _activeCardId = validActiveId;
    _unlockedCardIds = storedUnlocks;
    _playerName = profile['player_name'] as String;
    _checkingAccountNumber =
        account?['account_number'] as String? ?? accountNumber;
    _stocksAccountName =
        stocksAccount?['display_name'] as String? ?? 'Compte titres';
    _initialized = true;
    notifyListeners();
  }

  Future<void> activateCard(PrestigeCard card) async {
    if (!_unlockedCardIds.contains(card.id)) {
      throw StateError('Cette carte n’est pas débloquée.');
    }
    if (_activeCardId == card.id) return;
    _activeCardId = card.id;
    notifyListeners();
    await _accounts.saveCardState(
      activeCardId: card.id,
      unlockedCardIds: _unlockedCardIds,
    );
  }
}
