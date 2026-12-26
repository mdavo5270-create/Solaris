import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../database_constants.dart';

class InitialData {
  const InitialData._();

  static Future<void> seedIfNeeded(Database db) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final random = Random.secure();
    await db.transaction((txn) async {
      await _ensureAccount(
        txn,
        id: DatabaseConstants.accountChecking,
        type: 'checking',
        name: 'Compte courant',
        defaultBalance: 100000000,
        random: random,
        now: now,
      );
      await _ensureAccount(
        txn,
        id: DatabaseConstants.accountStocks,
        type: 'stocks',
        name: 'Compte Titres',
        defaultBalance: 0,
        random: random,
        now: now,
      );
      await _ensureAccount(
        txn,
        id: DatabaseConstants.accountCrypto,
        type: 'crypto',
        name: 'Compte Crypto',
        defaultBalance: 0,
        random: random,
        now: now,
      );
      await _ensureAccount(
        txn,
        id: DatabaseConstants.accountImmobilier,
        type: 'immo',
        name: 'Compte immobilier',
        defaultBalance: 0,
        random: random,
        now: now,
      );

      await _ensureAccount(
        txn,
        id: DatabaseConstants.accountBusiness,
        type: 'business',
        name: 'Compte Business',
        defaultBalance: 0,
        random: random,
        now: now,
      );

      final profile = await txn.query('game_profile', where: 'id = 1');
      if (profile.isEmpty) {
        await txn.insert('game_profile', {
          'id': 1,
          'world_seed': random.nextInt(0x7fffffff),
          'current_tick': 0,
          'last_tick_at': now,
          'player_name': 'Joueur',
          'active_card_id': 'base',
          'unlocked_card_ids': 'base',
        });
      }
    });
  }

  static Future<void> _ensureAccount(
    Transaction txn, {
    required String id,
    required String type,
    required String name,
    required int defaultBalance,
    required Random random,
    required int now,
  }) async {
    await txn.insert('bank_accounts', {
      'id': id,
      'balance_minor': defaultBalance,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    final rows = await txn.query(
      'bank_accounts',
      columns: const ['account_number', 'created_at'],
      where: 'id = ?',
      whereArgs: [id],
    );
    final accountNumber = rows.single['account_number'] as String;
    final createdAt = rows.single['created_at'] as int;
    final generatedNumber = accountNumber.isNotEmpty
        ? accountNumber
        : type == 'stocks'
        ? '${random.nextInt(100000000).toString().padLeft(8, '0')}5087'
        : await _freeNumber(txn, random);
    await txn.update(
      'bank_accounts',
      {
        'account_type': type,
        'display_name': name,
        'account_number': generatedNumber,
        'created_at': createdAt == 0 ? now : createdAt,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Numéro à 12 chiffres inutilisé. La terminaison 5087 reste réservée au
  /// Compte Titres.
  static Future<String> _freeNumber(Transaction txn, Random random) async {
    while (true) {
      final number = List.generate(
        3,
        (_) => random.nextInt(10000).toString().padLeft(4, '0'),
      ).join();
      if (number.endsWith('5087')) continue;
      final taken = await txn.query(
        'bank_accounts',
        columns: const ['id'],
        where: 'account_number = ?',
        whereArgs: [number],
      );
      if (taken.isEmpty) return number;
    }
  }
}
