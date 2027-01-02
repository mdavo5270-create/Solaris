import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/daos/account_dao.dart';
import '../../../../core/database/database_constants.dart';
import '../../../../core/engine/account_balance_events.dart';
import '../../../profil/taxes/application/tax_service.dart';
import '../../../profil/taxes/rules/tax_rules.dart';
import '../catalog/property_definition.dart';
import '../contracts/immo_models.dart';
import '../contracts/immo_repository.dart';
import '../rules/badge_rules.dart';
import '../rules/card_rules.dart';
import '../rules/immo_math.dart';
import '../rules/rent_rules.dart';
import '../rules/upgrade_rules.dart';

/// Accès SQLite du module Immobilier. Chaque opération est une transaction qui
/// verse d’abord les loyers échus, pour qu’un changement de carte ou de valeur
/// ne s’applique jamais rétroactivement.
class ImmoDao implements ImmoRepository {
  ImmoDao({
    Future<Database> Function()? databaseProvider,
    DateTime Function()? clock,
    Random? random,
  }) : _databaseProvider = databaseProvider ?? (() => AppDatabase.instance),
       _clock = clock ?? DateTime.now,
       _random = random ?? Random.secure();

  final Future<Database> Function() _databaseProvider;
  final DateTime Function() _clock;
  final Random _random;
  List<PropertyDefinition> _catalog = const [];

  static const _immo = DatabaseConstants.accountImmobilier;

  @override
  Future<void> initialize(List<PropertyDefinition> catalog) async {
    _catalog = catalog;
    final db = await _databaseProvider();
    await db.transaction((txn) async {
      for (final property in catalog) {
        final row = {
          'rank': property.rank,
          'tier': property.tier,
          'name': property.name,
          'district': property.district,
          'city': property.city,
          'price_minor': property.priceMinor,
        };
        // Pas de REPLACE : il supprimerait la ligne référencée.
        final updated = await txn.update(
          'property_catalog',
          row,
          where: 'id = ?',
          whereArgs: [property.id],
        );
        if (updated == 0) {
          await txn.insert('property_catalog', {'id': property.id, ...row});
        }
      }
      await txn.insert('immo_profile', {
        'id': 1,
        'selected_card_id': 'base',
        'unlocked_badges': '',
        'last_seen_at': _clock().millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      for (final card in ImmoCard.cards) {
        await txn.insert('immo_cards', {
          'card_id': card.id,
          'card_number': List.generate(16, (_) => _random.nextInt(10)).join(),
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    });
  }

  @override
  Future<ImmoSnapshot> load() => _run((txn, now) async {
    final profile = (await txn.query('immo_profile', where: 'id = 1')).single;
    final clockRollback =
        _clock().millisecondsSinceEpoch < (profile['last_seen_at']! as int);
    return _snapshot(txn, clockRollback: clockRollback);
  }, blockOnRollback: false);

  @override
  Future<ImmoResult> deposit(int amountMinor) => _transfer(
    DatabaseConstants.accountChecking,
    _immo,
    amountMinor,
    'deposit',
    ImmoResult.insufficientCheckingFunds,
  );

  @override
  Future<ImmoResult> withdraw(int amountMinor) => _transfer(
    _immo,
    DatabaseConstants.accountChecking,
    amountMinor,
    'withdraw',
    ImmoResult.insufficientFunds,
  );

  Future<ImmoResult> _transfer(
    String from,
    String to,
    int amountMinor,
    String kind,
    ImmoResult refusal,
  ) async {
    if (amountMinor < 100) return ImmoResult.invalidAmount;
    final db = await _databaseProvider();
    final profile = (await db.query('immo_profile', where: 'id = 1')).single;
    if (_clock().millisecondsSinceEpoch < (profile['last_seen_at']! as int)) {
      return ImmoResult.clockRollback;
    }
    final done = await AccountDao(databaseProvider: _databaseProvider).transfer(
      fromAccountId: from,
      toAccountId: to,
      amountMinor: amountMinor,
      kind: kind,
    );
    return done ? ImmoResult.done : refusal;
  }

  @override
  Future<ImmoResult> buy(String propertyId) => _run((txn, now) async {
    final property = _find(propertyId);
    if (property == null) return ImmoResult.unknownProperty;
    if (await _isOwned(txn, propertyId)) return ImmoResult.alreadyOwned;
    final upgrades = await txn.query(
      'property_upgrades',
      where: 'property_id = ?',
      whereArgs: [propertyId],
    );
    final retained = <UpgradeType>{};
    for (final row in upgrades) {
      final type = UpgradeType.byId(row['upgrade_id']! as String);
      if (type != null) retained.add(type);
    }
    final marketPrice = propertyValueMinor(property.priceMinor, retained);
    if (!await _debit(txn, marketPrice)) {
      return ImmoResult.insufficientFunds;
    }
    if (retained.isNotEmpty) {
      await txn.update(
        'property_upgrades',
        {'cost_minor': 0},
        where: 'property_id = ?',
        whereArgs: [propertyId],
      );
    }
    await txn.insert('owned_properties', {
      'property_id': propertyId,
      'purchase_price_minor': marketPrice,
      'purchased_at': now,
      'rent_anchor_at': now,
    });
    await _journal(txn, propertyId, 'buy', marketPrice, now);
    await _unlockBadges(txn);
    return ImmoResult.done;
  });

  @override
  Future<ImmoResult> upgrade(String propertyId, String upgradeId) => _run((
    txn,
    now,
  ) async {
    final property = _find(propertyId);
    final type = UpgradeType.byId(upgradeId);
    final owned = await txn.query(
      'owned_properties',
      where: 'property_id = ?',
      whereArgs: [propertyId],
    );
    if (type == null || property == null) return ImmoResult.unknownProperty;
    if (owned.isEmpty) return ImmoResult.notOwned;
    final done = await txn.query(
      'property_upgrades',
      where: 'property_id = ? AND upgrade_id = ?',
      whereArgs: [propertyId, upgradeId],
    );
    if (done.isNotEmpty) return ImmoResult.alreadyDone;
    final profile = (await txn.query('immo_profile', where: 'id = 1')).single;
    final cardId = profile['selected_card_id']! as String;
    final equipped = await _equippedBadges(txn, cardId);
    final cost = type.costMinor(
      property.priceMinor,
      discountBps: badgeUpgradeDiscountBps(equipped),
    );
    if (!await _debit(txn, cost)) return ImmoResult.insufficientFunds;
    await txn.insert('property_upgrades', {
      'property_id': propertyId,
      'upgrade_id': upgradeId,
      'cost_minor': cost,
      'done_at': now,
    });
    await _journal(txn, propertyId, 'upgrade', cost, now, upgradeId: upgradeId);
    await _unlockBadges(txn);
    return ImmoResult.done;
  });

  @override
  Future<ImmoResult> sell(String propertyId) => _run((txn, now) async {
    final item = (await _owned(txn))[propertyId];
    if (item == null) return ImmoResult.notOwned;
    final profile = (await txn.query('immo_profile', where: 'id = 1')).single;
    final equipped = await _equippedBadges(
      txn,
      profile['selected_card_id']! as String,
    );
    final proceeds = saleProceedsMinor(
      item.valueMinor,
      feeDiscountBps: badgeSaleFeeDiscountBps(equipped),
    );
    await txn.delete(
      'owned_properties',
      where: 'property_id = ?',
      whereArgs: [propertyId],
    );
    final basisMinor =
        BigInt.from(item.purchasePriceMinor) +
        BigInt.from(item.upgradeSpendMinor);
    final netProceeds = BigInt.from(proceeds);
    final profitMinor = netProceeds > basisMinor
        ? netProceeds - basisMinor
        : BigInt.zero;
    final principalMinor = (netProceeds - profitMinor).toInt();
    final creditedProfitMinor = await _creditEarnings(txn, profitMinor.toInt());
    final actualCreditMinor = principalMinor + creditedProfitMinor;
    await _credit(txn, actualCreditMinor);
    final ledgerId = await _journal(
      txn,
      propertyId,
      'sell',
      proceeds,
      now,
      creditedMinor: actualCreditMinor,
      cappedMinor: profitMinor.toInt() - creditedProfitMinor,
    );
    await TaxService.recordTaxableEvent(
      txn,
      source: TaxSource.realEstate,
      reference: 'property-ledger:$ledgerId',
      description: 'Plus-value immobilière réalisée sur $propertyId',
      amountMinor: creditedProfitMinor,
      atMs: now,
    );
    return ImmoResult.done;
  });

  @override
  Future<void> toggleFavorite(String propertyId) async {
    final db = await _databaseProvider();
    await db.transaction((txn) async {
      final profile = (await txn.query('immo_profile', where: 'id = 1')).single;
      if (_clock().millisecondsSinceEpoch < (profile['last_seen_at']! as int)) {
        throw StateError(
          'Horloge incohérente : rétablissez l’heure avant toute opération.',
        );
      }
      final removed = await txn.delete(
        'property_favorites',
        where: 'property_id = ?',
        whereArgs: [propertyId],
      );
      if (removed == 0) {
        await txn.insert('property_favorites', {'property_id': propertyId});
      }
    });
  }

  @override
  Future<ImmoResult> selectCard(String cardId) => _run((txn, _) async {
    final matches = ImmoCard.cards.where((card) => card.id == cardId);
    if (matches.isEmpty || !isCardUnlocked(matches.first, await _badges(txn))) {
      return ImmoResult.cardLocked;
    }
    await txn.update('immo_profile', {
      'selected_card_id': cardId,
    }, where: 'id = 1');
    return ImmoResult.done;
  });

  @override
  Future<ImmoResult> toggleEquippedBadge({
    required String cardId,
    required String badgeId,
    int? slotIndex,
  }) => _run((txn, _) async {
    final cards = ImmoCard.cards.where((card) => card.id == cardId);
    if (cards.isEmpty || !isCardUnlocked(cards.first, await _badges(txn))) {
      return ImmoResult.cardLocked;
    }
    if (!ImmoBadge.badges.any((badge) => badge.id == badgeId) ||
        !(await _badges(txn)).contains(badgeId)) {
      return ImmoResult.badgeLocked;
    }
    final equipped = await txn.query(
      'immo_equipped_badges',
      where: 'card_id = ? AND badge_id = ?',
      whereArgs: [cardId, badgeId],
    );
    if (equipped.isNotEmpty) {
      await txn.delete(
        'immo_equipped_badges',
        where: 'card_id = ? AND badge_id = ?',
        whereArgs: [cardId, badgeId],
      );
      return ImmoResult.done;
    }
    final occupied = await txn.query(
      'immo_equipped_badges',
      columns: const ['slot_index'],
      where: 'card_id = ?',
      whereArgs: [cardId],
    );
    final usedSlots = {for (final row in occupied) row['slot_index']! as int};
    final targetSlot =
        slotIndex ??
        List<int>.generate(
          cards.first.maxBadgeSlots,
          (index) => index,
        ).firstWhere((index) => !usedSlots.contains(index), orElse: () => -1);
    if (targetSlot < 0 ||
        targetSlot >= cards.first.maxBadgeSlots ||
        usedSlots.contains(targetSlot)) {
      return ImmoResult.badgeSlotsFull;
    }
    await txn.insert('immo_equipped_badges', {
      'card_id': cardId,
      'badge_id': badgeId,
      'slot_index': targetSlot,
    });
    return ImmoResult.done;
  });

  Future<T> _run<T>(
    Future<T> Function(Transaction txn, int nowMs) action, {
    bool blockOnRollback = true,
  }) async {
    final db = await _databaseProvider();
    var balanceChanged = false;
    final result = await db.transaction((txn) async {
      final profile = (await txn.query('immo_profile', where: 'id = 1')).single;
      final nowForClock = _clock().millisecondsSinceEpoch;
      if (blockOnRollback && nowForClock < (profile['last_seen_at']! as int)) {
        if (T == ImmoResult) {
          return ImmoResult.clockRollback as T;
        }
        throw StateError('Horloge immobilière incohérente.');
      }
      final before = await _immoBalance(txn);
      final now = await _settleRent(txn, profile: profile);
      final result = await action(txn, now);
      balanceChanged = before != await _immoBalance(txn);
      return result;
    });
    if (balanceChanged) AccountBalanceEvents.notify();
    return result;
  }

  /// Verse les loyers échus et renvoie l’heure à utiliser. Si l’horloge a
  /// reculé, rien n’est versé et la dernière heure connue est conservée.
  Future<int> _settleRent(
    Transaction txn, {
    Map<String, Object?>? profile,
  }) async {
    profile ??= (await txn.query('immo_profile', where: 'id = 1')).single;
    final lastSeen = profile['last_seen_at']! as int;
    final now = _clock().millisecondsSinceEpoch;
    if (now < lastSeen) return lastSeen;

    final card = ImmoCard.byId(profile['selected_card_id']! as String);
    final bonus =
        card.rentBonusBps +
        badgeRentBonusBps(await _equippedBadges(txn, card.id));
    final owned = await _owned(txn);
    final anchors = await txn.query('owned_properties');
    for (final row in anchors) {
      final id = row['property_id']! as String;
      final item = owned[id];
      if (item == null) continue;
      final accrual = accrueRent(
        nowMs: now,
        anchorMs: row['rent_anchor_at']! as int,
      );
      if (accrual.periods == 0) continue;
      final rent = monthlyRentMinor(item.valueMinor, bonusBps: bonus);
      final amount = rent * accrual.periods;
      final credited = await _creditEarnings(txn, amount);
      final rentLedgerId = await txn.insert('rent_ledger', {
        'property_id': id,
        'periods': accrual.periods,
        'rent_per_period_minor': rent,
        'amount_minor': credited,
        'capped_minor': amount - credited,
        'paid_at': now,
      });
      await TaxService.recordTaxableEvent(
        txn,
        source: TaxSource.realEstate,
        reference: 'rent-ledger:$rentLedgerId',
        description: 'Loyer encaissé pour le bien $id',
        amountMinor: credited,
        atMs: now,
      );
      await txn.update(
        'owned_properties',
        {'rent_anchor_at': accrual.anchorMs},
        where: 'property_id = ?',
        whereArgs: [id],
      );
    }
    await txn.update('immo_profile', {'last_seen_at': now}, where: 'id = 1');
    return now;
  }

  PropertyDefinition? _find(String id) {
    for (final property in _catalog) {
      if (property.id == id) return property;
    }
    return null;
  }

  Future<bool> _isOwned(Transaction txn, String id) async => (await txn.query(
    'owned_properties',
    where: 'property_id = ?',
    whereArgs: [id],
  )).isNotEmpty;

  Future<bool> _debit(Transaction txn, int amount) async =>
      await txn.rawUpdate(
        'UPDATE bank_accounts SET balance_minor = balance_minor - ? WHERE id = ? AND balance_minor >= ?',
        [amount, _immo, amount],
      ) ==
      1;

  Future<void> _credit(Transaction txn, int amount) async {
    final changed = await txn.rawUpdate(
      'UPDATE bank_accounts SET balance_minor = balance_minor + ? WHERE id = ?',
      [amount, _immo],
    );
    if (changed != 1) throw StateError('Compte immobilier introuvable');
  }

  Future<int> _creditEarnings(Transaction txn, int amount) async {
    final profile = (await txn.query(
      'immo_profile',
      columns: const ['selected_card_id'],
      where: 'id = 1',
    )).single;
    final card = ImmoCard.byId(profile['selected_card_id']! as String);
    final account = (await txn.query(
      'bank_accounts',
      columns: const ['balance_minor'],
      where: 'id = ?',
      whereArgs: [_immo],
    )).single;
    final balance = account['balance_minor']! as int;
    final cap = card.earningsCapMinor;
    final credited = cap == null
        ? amount
        : (cap - balance).clamp(0, amount).toInt();
    if (credited > 0) await _credit(txn, credited);
    return credited;
  }

  Future<int> _immoBalance(Transaction txn) async {
    final rows = await txn.query(
      'bank_accounts',
      columns: const ['balance_minor'],
      where: 'id = ?',
      whereArgs: [_immo],
    );
    if (rows.isEmpty) throw StateError('Compte immobilier introuvable');
    return rows.single['balance_minor']! as int;
  }

  Future<int> _journal(
    Transaction txn,
    String propertyId,
    String kind,
    int amount,
    int now, {
    String? upgradeId,
    int? creditedMinor,
    int cappedMinor = 0,
  }) => txn.insert('property_ledger', {
    'property_id': propertyId,
    'kind': kind,
    'upgrade_id': upgradeId,
    'amount_minor': amount,
    'credited_minor': creditedMinor,
    'capped_minor': cappedMinor,
    'created_at': now,
  });

  Future<Set<String>> _badges(Transaction txn) async {
    final row = (await txn.query('immo_profile', where: 'id = 1')).single;
    return (row['unlocked_badges']! as String)
        .split(',')
        .where((id) => id.isNotEmpty)
        .toSet();
  }

  Future<Set<String>> _equippedBadges(Transaction txn, String cardId) async => {
    for (final row in await txn.query(
      'immo_equipped_badges',
      columns: const ['badge_id'],
      where: 'card_id = ?',
      whereArgs: [cardId],
    ))
      row['badge_id']! as String,
  };

  Future<int> _totalUpgradeCount(Transaction txn) async =>
      Sqflite.firstIntValue(
        await txn.rawQuery(
          "SELECT COUNT(*) FROM property_ledger WHERE kind = 'upgrade'",
        ),
      )!;

  Future<BadgeProgressState> _badgeProgressState(Transaction txn) async {
    final owned = await _owned(txn);
    final ownedByTier = <int, int>{};
    var valueMinor = 0;
    for (final item in owned.values) {
      ownedByTier.update(
        item.property.tier,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
      valueMinor += item.valueMinor;
    }
    return BadgeProgressState(
      ownedByTier: ownedByTier,
      totalOwned: owned.length,
      totalUpgrades: await _totalUpgradeCount(txn),
      propertyValueMinor: valueMinor,
    );
  }

  /// Un badge obtenu reste acquis, même après une vente.
  Future<void> _unlockBadges(Transaction txn) async {
    final badges = await _badges(txn);
    final progress = await _badgeProgressState(txn);
    for (final badge in ImmoBadge.badges) {
      if (badge.isEarned(progress)) {
        badges.add(badge.id);
      }
    }
    await txn.update('immo_profile', {
      'unlocked_badges': badges.join(','),
    }, where: 'id = 1');
  }

  Future<Map<String, OwnedProperty>> _owned(Transaction txn) async {
    final upgrades = await txn.query('property_upgrades');
    final result = <String, OwnedProperty>{};
    for (final row in await txn.query(
      'owned_properties',
      orderBy: 'purchased_at ASC, property_id ASC',
    )) {
      final id = row['property_id']! as String;
      final property = _find(id);
      if (property == null) continue;
      final mine = upgrades.where((u) => u['property_id'] == id);
      result[id] = OwnedProperty(
        property: property,
        purchasePriceMinor: row['purchase_price_minor']! as int,
        upgrades: {
          for (final u in mine) UpgradeType.byId(u['upgrade_id']! as String)!,
        },
        upgradeSpendMinor: mine.fold(
          0,
          (sum, u) => sum + (u['cost_minor']! as int),
        ),
      );
    }
    return result;
  }

  Future<ImmoSnapshot> _snapshot(
    Transaction txn, {
    bool clockRollback = false,
  }) async {
    Future<Map<String, Object?>> account(String id) async => (await txn.query(
      'bank_accounts',
      where: 'id = ?',
      whereArgs: [id],
    )).single;

    final immo = await account(_immo);
    final checking = await account(DatabaseConstants.accountChecking);
    final game = (await txn.query('game_profile', where: 'id = 1')).single;
    final profile = (await txn.query('immo_profile', where: 'id = 1')).single;
    final rentCapLostMinor = Sqflite.firstIntValue(
      await txn.rawQuery(
        'SELECT COALESCE(SUM(capped_minor), 0) FROM rent_ledger',
      ),
    )!;
    final upgradeRows = await txn.query('property_upgrades');
    final upgradesByProperty = <String, Set<UpgradeType>>{};
    for (final row in upgradeRows) {
      final type = UpgradeType.byId(row['upgrade_id']! as String);
      if (type != null) {
        upgradesByProperty
            .putIfAbsent(row['property_id']! as String, () => <UpgradeType>{})
            .add(type);
      }
    }
    final owned = await _owned(txn);
    final equippedByCard = <String, Set<String>>{};
    final equippedSlotsByCard = <String, Map<String, int>>{};
    for (final row in await txn.query(
      'immo_equipped_badges',
      orderBy: 'card_id ASC, slot_index ASC',
    )) {
      equippedByCard
          .putIfAbsent(row['card_id']! as String, () => <String>{})
          .add(row['badge_id']! as String);
      equippedSlotsByCard.putIfAbsent(
        row['card_id']! as String,
        () => <String, int>{},
      )[row['badge_id']! as String] = row['slot_index']! as int;
    }
    return ImmoSnapshot(
      balanceMinor: immo['balance_minor']! as int,
      checkingBalanceMinor: checking['balance_minor']! as int,
      playerName: game['player_name']! as String,
      accountName: immo['display_name']! as String,
      accountNumber: immo['account_number']! as String,
      catalog: _catalog,
      owned: owned,
      favorites: {
        for (final row in await txn.query('property_favorites'))
          row['property_id']! as String,
      },
      badges: await _badges(txn),
      selectedCardId: profile['selected_card_id']! as String,
      totalUpgradeCount: await _totalUpgradeCount(txn),
      equippedBadgesByCard: equippedByCard,
      equippedBadgeSlotsByCard: equippedSlotsByCard,
      retainedUpgrades: upgradesByProperty,
      rentCapLostMinor: rentCapLostMinor,
      cardNumbers: {
        for (final row in await txn.query('immo_cards'))
          row['card_id']! as String: row['card_number']! as String,
      },
      clockRollback: clockRollback,
    );
  }
}
