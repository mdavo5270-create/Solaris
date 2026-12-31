import 'package:flutter/foundation.dart';

import '../../../core/database/daos/account_dao.dart';
import '../../../core/database/database_constants.dart';
import '../models/prestige_card.dart';

class WalletController extends ChangeNotifier {
  static const playerName = 'Joueur';
  static const accountNumber = '';

  WalletController({
    AccountDao? accounts,
    Future<BigInt> Function()? totalFortuneProvider,
  }) : _accounts = accounts ?? AccountDao(),
       _totalFortuneProvider = totalFortuneProvider;

  final AccountDao _accounts;
  final Future<BigInt> Function()? _totalFortuneProvider;
  String _activeCardId = 'base';
  Set<String> _unlockedCardIds = {'base'};
  String _currentPlayerName = playerName;
  String _stocksAccountNumber = '';
  BigInt _fortuneMinor = BigInt.zero;
  bool _initialized = false;

  PrestigeCard get activeCard => PrestigeCard.cards.firstWhere(
    (card) => card.id == _activeCardId,
    orElse: () => PrestigeCard.cards.first,
  );
  Set<String> get unlockedCardIds => Set.unmodifiable(_unlockedCardIds);
  String get currentPlayerName => _currentPlayerName;
  String get stocksAccountName => 'Compte Titres';
  String get stocksAccountNumber => _stocksAccountNumber;
  BigInt get fortuneMinor => _fortuneMinor;
  bool get initialized => _initialized;

  /// Avec [persistCardState] à faux, les cartes enregistrées sont reprises
  /// telles quelles : des prix anciens ne doivent ni débloquer ni retirer une
  /// carte (elle fixe le plafond des dividendes). [updateFortune] les
  /// recalculera ensuite.
  Future<void> initialize({
    BigInt? portfolioMarketValueMinor,
    BigInt? totalFortuneMinor,
    bool persistCardState = true,
  }) async {
    if (_initialized) return;

    final profile = await _accounts.getProfile();
    final checkingAccount = await _accounts.getAccount(
      DatabaseConstants.accountChecking,
    );
    final stocksAccount = await _accounts.getAccount(
      DatabaseConstants.accountStocks,
    );
    if (checkingAccount == null || stocksAccount == null) {
      throw StateError('Les comptes nécessaires au portefeuille sont absents.');
    }

    final playerName = profile['player_name'] as String?;
    _currentPlayerName = playerName == null || playerName.trim().isEmpty
        ? WalletController.playerName
        : playerName.trim();
    _stocksAccountNumber = stocksAccount['account_number'] as String? ?? '';
    final checkingMinor =
        (checkingAccount['balance_minor'] as num?)?.toInt() ?? 0;
    final stocksMinor = (stocksAccount['balance_minor'] as num?)?.toInt() ?? 0;
    final completeFortune = persistCardState
        ? totalFortuneMinor ?? await _totalFortuneProvider?.call()
        : null;
    _fortuneMinor =
        completeFortune ??
        BigInt.from(checkingMinor) +
            BigInt.from(stocksMinor) +
            (portfolioMarketValueMinor ?? BigInt.zero);

    final storedUnlocks = (profile['unlocked_card_ids'] as String? ?? 'base')
        .split(',')
        .where((id) => id.isNotEmpty)
        .toSet();
    final eligibleUnlocks = _orderedCardIds({
      'base',
      ...storedUnlocks,
      if (persistCardState) ..._eligibleCards(_fortuneMinor),
    });
    final savedActiveCardId = profile['active_card_id'] as String? ?? 'base';
    _unlockedCardIds = eligibleUnlocks;
    _activeCardId = eligibleUnlocks.contains(savedActiveCardId)
        ? savedActiveCardId
        : 'base';

    if (!setEquals(storedUnlocks, eligibleUnlocks) ||
        savedActiveCardId != _activeCardId) {
      await _accounts.saveCardState(
        activeCardId: _activeCardId,
        unlockedCardIds: eligibleUnlocks,
      );
    }
    _initialized = true;
    notifyListeners();
  }

  Future<void> updateFortune({
    required int checkingCashMinor,
    required int stocksCashMinor,
    required BigInt portfolioMarketValueMinor,
    BigInt? totalFortuneMinor,
  }) async {
    if (!_initialized) {
      throw StateError(
        'Le portefeuille doit être initialisé avant sa mise à jour.',
      );
    }
    _fortuneMinor =
        totalFortuneMinor ??
        await _totalFortuneProvider?.call() ??
        BigInt.from(checkingCashMinor) +
            BigInt.from(stocksCashMinor) +
            portfolioMarketValueMinor;
    final eligibleUnlocks = _orderedCardIds({
      ..._unlockedCardIds,
      ..._eligibleCards(_fortuneMinor),
    });
    final activeCardId = eligibleUnlocks.contains(_activeCardId)
        ? _activeCardId
        : 'base';
    if (setEquals(eligibleUnlocks, _unlockedCardIds) &&
        activeCardId == _activeCardId) {
      return;
    }

    await _accounts.saveCardState(
      activeCardId: activeCardId,
      unlockedCardIds: eligibleUnlocks,
    );
    _unlockedCardIds = eligibleUnlocks;
    _activeCardId = activeCardId;
    notifyListeners();
  }

  Future<void> activateCard(PrestigeCard card) async {
    if (!_unlockedCardIds.contains(card.id)) {
      throw StateError('Cette carte n’est pas encore débloquée.');
    }
    if (_activeCardId == card.id) return;

    await _accounts.saveCardState(
      activeCardId: card.id,
      unlockedCardIds: _unlockedCardIds,
    );
    _activeCardId = card.id;
    notifyListeners();
  }

  Set<String> _eligibleCards(BigInt fortuneMinor) => {
    for (final card in PrestigeCard.cards)
      if (fortuneMinor >= BigInt.from(card.unlockThresholdMinor)) card.id,
  };

  Set<String> _orderedCardIds(Set<String> ids) => {
    for (final card in PrestigeCard.cards)
      if (ids.contains(card.id)) card.id,
    ...ids.where((id) => !PrestigeCard.cards.any((card) => card.id == id)),
  };
}
