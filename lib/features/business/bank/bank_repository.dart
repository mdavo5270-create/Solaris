import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_constants.dart';
import '../../../core/engine/account_balance_events.dart';
import '../../profil/taxes/application/tax_service.dart';
import '../../profil/taxes/rules/tax_rules.dart';
import 'bank_engine.dart';

enum BankOpenResult {
  opened,
  alreadyActive,
  noSlot,
  insufficientFunds,
  invalidName,
}

class BankRepository {
  BankRepository({
    Future<Database> Function()? databaseProvider,
    int Function()? clock,
  }) : _database = databaseProvider ?? (() => AppDatabase.instance),
       _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch);

  final Future<Database> Function() _database;
  final int Function() _clock;
  static const _businessAccount = DatabaseConstants.accountBusiness;

  int _safeInt(BigInt value, String label) {
    if (value < BigInt.zero || value > BankRules.maxSafeMinor) {
      throw StateError('$label exceeds the exact money range.');
    }
    return value.toInt();
  }

  Future<int> _balance(DatabaseExecutor txn, String accountId) async {
    final rows = await txn.query(
      'bank_accounts',
      columns: const ['balance_minor'],
      where: 'id = ?',
      whereArgs: [accountId],
      limit: 1,
    );
    if (rows.isEmpty) throw StateError('Compte bancaire absent : $accountId');
    return rows.single['balance_minor']! as int;
  }

  Future<bool> _move(
    DatabaseExecutor txn,
    int amountMinor, {
    required String reference,
    required int nowMs,
  }) async {
    if (amountMinor == 0) return true;
    final before = await _balance(txn, _businessAccount);
    final after = BigInt.from(before) + BigInt.from(amountMinor);
    if (after < BigInt.zero || after > BankRules.maxSafeMinor) return false;
    final changed = amountMinor < 0
        ? await txn.rawUpdate(
            'UPDATE bank_accounts SET balance_minor = balance_minor - ? '
            'WHERE id = ? AND balance_minor >= ?',
            [-amountMinor, _businessAccount, -amountMinor],
          )
        : await txn.rawUpdate(
            'UPDATE bank_accounts SET balance_minor = balance_minor + ? WHERE id = ?',
            [amountMinor, _businessAccount],
          );
    if (changed != 1) return false;
    await txn.insert('account_ledger', {
      'account_id': _businessAccount,
      'amount_minor': amountMinor,
      'balance_after_minor': _safeInt(after, 'Account balance'),
      'event_type': 'bank',
      'reference': reference,
      'created_at_ms': nowMs,
    });
    return true;
  }

  Future<void> _recordBankEvent(
    DatabaseExecutor txn, {
    required String type,
    required int amount,
    required int balanceAfter,
    required String note,
    required int atMs,
  }) => txn.insert('bank_ledger', {
    'event_type': type,
    'amount_minor': amount.abs(),
    'balance_after_minor': balanceAfter,
    'note': note,
    'created_at_ms': atMs,
  });

  Future<int> _marketIndex(DatabaseExecutor txn) async {
    final rows = await txn.query(
      'market_state',
      columns: const ['price_minor'],
    );
    final total = rows.fold(
      BigInt.zero,
      (sum, row) => sum + BigInt.from(row['price_minor']! as int),
    );
    return _safeInt(total, 'Market index');
  }

  Future<BankOpenResult> open(String name) async {
    final cleanName = name.trim().isEmpty ? 'Banque Solaris' : name.trim();
    if (cleanName.length > 40) return BankOpenResult.invalidName;
    final db = await _database();
    var changedBalance = false;
    final result = await db.transaction((txn) async {
      final states = await txn.query('bank_company', where: 'id = 1');
      if (states.isNotEmpty && states.single['status'] == 'active') {
        return BankOpenResult.alreadyActive;
      }
      final slotRows = await txn.query(
        'business_state',
        columns: const ['slots_owned'],
        where: 'id = 1',
      );
      if (slotRows.isEmpty) throw StateError('Emplacements Business absents.');
      final companies = await txn.rawQuery(
        'SELECT COUNT(*) AS used FROM business_companies',
      );
      final usedSlots = companies.single['used']! as int;
      final ownedSlots = slotRows.single['slots_owned']! as int;
      if (usedSlots >= ownedSlots) {
        return BankOpenResult.noSlot;
      }
      final balance = await _balance(txn, _businessAccount);
      if (balance < BankRules.openingMinor) {
        return BankOpenResult.insufficientFunds;
      }
      final now = _clock();
      if (!await _move(
        txn,
        -BankRules.openingMinor,
        reference: 'bank:open:$now',
        nowMs: now,
      )) {
        return BankOpenResult.insufficientFunds;
      }
      final existing = await txn.query(
        'business_companies',
        where: 'id = ?',
        whereArgs: ['banque'],
      );
      if (existing.isEmpty) {
        await txn.insert('business_companies', {
          'id': 'banque',
          'category': 'banque',
          'name': cleanName,
          'created_at_ms': now,
        });
      } else {
        await txn.update(
          'business_companies',
          {'name': cleanName, 'created_at_ms': now},
          where: 'id = ?',
          whereArgs: ['banque'],
        );
      }
      final values = {
        'id': 1,
        'status': 'active',
        'level': 1,
        'equity_minor': BankRules.equityMinor,
        'deposits_minor': 0,
        'invested_minor': BankRules.openingMinor,
        'year_profit_minor': 0,
        'cycle_count': 0,
        'total_paid_minor': 0,
        'last_cycle_ms': now,
        'last_index_minor': await _marketIndex(txn),
        'upgrade_end_ms': 0,
        'last_new_deposits_minor': 0,
        'last_credit_minor': 0,
        'last_interest_minor': 0,
        'last_tax_minor': 0,
        'last_net_minor': 0,
      };
      if (states.isEmpty) {
        await txn.insert('bank_company', values);
      } else {
        await txn.update('bank_company', values, where: 'id = 1');
      }
      await _recordBankEvent(
        txn,
        type: 'opened',
        amount: BankRules.openingMinor,
        balanceAfter: BankRules.equityMinor,
        note: 'Ouverture de la banque.',
        atMs: now,
      );
      changedBalance = true;
      return BankOpenResult.opened;
    });
    if (changedBalance) AccountBalanceEvents.notify();
    return result;
  }

  Future<Map<String, Object?>?> advance() async {
    final db = await _database();
    var balanceChanged = false;
    final result = await db.transaction((txn) async {
      final rows = await txn.query('bank_company', where: 'id = 1');
      if (rows.isEmpty) return null;
      final state = Map<String, Object?>.from(rows.single);
      if (state['status'] == 'closed') return null;
      if (state['status'] != 'active') {
        state['balance_minor'] = await _balance(txn, _businessAccount);
        state['name'] = await _bankName(txn);
        return state;
      }

      final now = _clock();
      final lastCycle = state['last_cycle_ms']! as int;
      if (now < lastCycle) {
        state['balance_minor'] = await _balance(txn, _businessAccount);
        state['name'] = await _bankName(txn);
        return state;
      }
      final dueCycles = (now - lastCycle) ~/ BankRules.cycleMs;
      final count = dueCycles.clamp(0, BankRules.maxCatchUp).toInt();
      var level = state['level']! as int;
      var upgradeEnd = state['upgrade_end_ms']! as int;
      var equity = state['equity_minor']! as int;
      var deposits = state['deposits_minor']! as int;
      var yearProfit = state['year_profit_minor']! as int;
      var cycleCount = state['cycle_count']! as int;
      var totalPaid = state['total_paid_minor']! as int;
      final lastIndex = state['last_index_minor']! as int;
      final currentIndex = await _marketIndex(txn);

      if (equity <= 0) {
        return _bankruptcy(txn, state, now, equity);
      }

      if (count > 0) {
        for (var index = 1; index <= count; index++) {
          final cycleAt = lastCycle + index * BankRules.cycleMs;
          if (upgradeEnd > 0 && cycleAt >= upgradeEnd) {
            level++;
            upgradeEnd = 0;
            await _recordBankEvent(
              txn,
              type: 'upgrade_completed',
              amount: 0,
              balanceAfter: equity,
              note: 'Agrandissement du coffre terminé.',
              atMs: cycleAt,
            );
          }
          final interpolatedIndex = dueCycles == 0
              ? currentIndex
              : _safeInt(
                  BigInt.from(lastIndex) +
                      (BigInt.from(currentIndex) - BigInt.from(lastIndex)) *
                          BigInt.from(index) ~/
                          BigInt.from(dueCycles),
                  'Interpolated market index',
                );
          final priorIndex = index == 1
              ? lastIndex
              : _safeInt(
                  BigInt.from(lastIndex) +
                      (BigInt.from(currentIndex) - BigInt.from(lastIndex)) *
                          BigInt.from(index - 1) ~/
                          BigInt.from(dueCycles),
                  'Interpolated market index',
                );
          final returnBps = priorIndex <= 0
              ? 0
              : bankMulDiv(
                  interpolatedIndex - priorIndex,
                  10000,
                  priorIndex,
                ).clamp(-2000, 2000);
          final cycle = BankCycle(
            equityMinor: equity,
            depositsMinor: deposits,
            capacityMinor: BankRules.capacityMinor(level),
            stockReturnBps: returnBps,
          );
          deposits += cycle.newDepositsMinor;
          cycleCount++;
          final taxEventId = await TaxService.recordTaxableEvent(
            txn,
            source: TaxSource.bank,
            reference: 'bank-cycle:$cycleAt',
            description: 'Revenu net du cycle bancaire',
            amountMinor: cycle.grossMinor > 0 ? cycle.grossMinor : 0,
            atMs: cycleAt,
          );
          final taxRows = taxEventId == null
              ? const <Map<String, Object?>>[]
              : await txn.query(
                  'taxable_income_events',
                  columns: const ['tax_due_minor'],
                  where: 'id = ?',
                  whereArgs: [taxEventId],
                  limit: 1,
                );
          final tax = taxRows.isEmpty
              ? 0
              : taxRows.single['tax_due_minor']! as int;
          final net = cycle.grossMinor - tax;
          yearProfit += net;
          state['last_new_deposits_minor'] = cycle.newDepositsMinor;
          state['last_credit_minor'] = cycle.creditMinor;
          state['last_interest_minor'] = cycle.interestPaidMinor;
          state['last_tax_minor'] = tax;
          state['last_net_minor'] = net;
          await _recordBankEvent(
            txn,
            type: 'cycle',
            amount: net,
            balanceAfter: equity + deposits,
            note: 'Cycle bancaire $cycleCount.',
            atMs: cycleAt,
          );
          if (cycleCount % BankRules.cyclesPerYear != 0) continue;

          if (yearProfit > 0) {
            if (!await _move(
              txn,
              yearProfit,
              reference: 'bank:payout:$cycleAt',
              nowMs: cycleAt,
            )) {
              return _bankruptcy(txn, state, cycleAt, equity);
            }
            totalPaid += yearProfit;
            await _recordBankEvent(
              txn,
              type: 'profit_paid',
              amount: yearProfit,
              balanceAfter: equity + deposits,
              note: 'Bénéfice annuel versé au Compte Business.',
              atMs: cycleAt,
            );
            yearProfit = 0;
            balanceChanged = true;
          } else if (yearProfit < 0) {
            equity += yearProfit;
            yearProfit = 0;
            if (equity <= 0) {
              state['level'] = level;
              state['equity_minor'] = 0;
              state['deposits_minor'] = deposits;
              state['year_profit_minor'] = 0;
              state['cycle_count'] = cycleCount;
              state['total_paid_minor'] = totalPaid;
              state['last_cycle_ms'] = cycleAt;
              state['last_index_minor'] = interpolatedIndex;
              state['upgrade_end_ms'] = upgradeEnd;
              await _bankruptcy(txn, state, cycleAt, equity);
              return state;
            }
          }
        }
      } else if (upgradeEnd > 0 && now >= upgradeEnd) {
        level++;
        upgradeEnd = 0;
        await _recordBankEvent(
          txn,
          type: 'upgrade_completed',
          amount: 0,
          balanceAfter: equity + deposits,
          note: 'Agrandissement du coffre terminé.',
          atMs: now,
        );
      }

      state
        ..['level'] = level
        ..['equity_minor'] = equity
        ..['deposits_minor'] = deposits
        ..['year_profit_minor'] = yearProfit
        ..['cycle_count'] = cycleCount
        ..['total_paid_minor'] = totalPaid
        ..['last_cycle_ms'] = lastCycle + count * BankRules.cycleMs
        ..['last_index_minor'] = count == dueCycles
            ? currentIndex
            : dueCycles == 0
            ? lastIndex
            : _safeInt(
                BigInt.from(lastIndex) +
                    (BigInt.from(currentIndex) - BigInt.from(lastIndex)) *
                        BigInt.from(count) ~/
                        BigInt.from(dueCycles),
                'Interpolated market index',
              )
        ..['upgrade_end_ms'] = upgradeEnd;
      await txn.update('bank_company', state, where: 'id = 1');
      state['balance_minor'] = await _balance(txn, _businessAccount);
      state['name'] = await _bankName(txn);
      return state;
    });
    if (balanceChanged) AccountBalanceEvents.notify();
    return result;
  }

  Future<Map<String, Object?>> _bankruptcy(
    DatabaseExecutor txn,
    Map<String, Object?> state,
    int now,
    int equity,
  ) async {
    await txn.update('bank_company', {
      'status': 'bankrupt',
      'equity_minor': equity < 0 ? 0 : equity,
      'year_profit_minor': 0,
      'last_cycle_ms': now,
      'upgrade_end_ms': 0,
    }, where: 'id = 1');
    await txn.delete(
      'business_companies',
      where: 'category = ?',
      whereArgs: ['banque'],
    );
    await _recordBankEvent(
      txn,
      type: 'bankruptcy',
      amount: 0,
      balanceAfter: equity < 0 ? 0 : equity,
      note: 'Faillite : les fonds propres ne couvrent plus les pertes.',
      atMs: now,
    );
    state['status'] = 'bankrupt';
    state['balance_minor'] = await _balance(txn, _businessAccount);
    state['name'] = 'Banque en faillite';
    return state;
  }

  Future<String> _bankName(DatabaseExecutor txn) async {
    final rows = await txn.query(
      'business_companies',
      columns: const ['name'],
      where: 'category = ?',
      whereArgs: ['banque'],
      limit: 1,
    );
    return rows.isEmpty ? 'Banque' : rows.single['name']! as String;
  }

  Future<String?> expand() async {
    await advance();
    final db = await _database();
    var changedBalance = false;
    final result = await db.transaction((txn) async {
      final rows = await txn.query('bank_company', where: 'id = 1');
      if (rows.isEmpty || rows.single['status'] != 'active') {
        return 'La banque n’est pas active ou a fait faillite.';
      }
      final state = rows.single;
      final level = state['level']! as int;
      if (state['upgrade_end_ms']! as int > 0) {
        return 'Agrandissement en cours.';
      }
      if (level >= BankRules.maxLevel) return 'Coffre au maximum.';
      final cost = BankRules.upgradeCostMinor(level);
      final now = _clock();
      if (!await _move(
        txn,
        -cost,
        reference: 'bank:upgrade:$now',
        nowMs: now,
      )) {
        return 'Solde insuffisant pour agrandir le coffre.';
      }
      await txn.update('bank_company', {
        'upgrade_end_ms': now + BankRules.upgradeMs(level),
        'invested_minor': (state['invested_minor']! as int) + cost,
      }, where: 'id = 1');
      await _recordBankEvent(
        txn,
        type: 'upgrade_started',
        amount: cost,
        balanceAfter:
            (state['equity_minor']! as int) + (state['deposits_minor']! as int),
        note: 'Agrandissement du coffre commencé.',
        atMs: now,
      );
      changedBalance = true;
      return null;
    });
    if (changedBalance) AccountBalanceEvents.notify();
    return result;
  }

  Future<void> rename(String name) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty || cleanName.length > 40) return;
    final db = await _database();
    await db.transaction((txn) async {
      final rows = await txn.query(
        'bank_company',
        columns: const ['status'],
        where: 'id = 1',
      );
      if (rows.isEmpty || rows.single['status'] != 'active') return;
      await txn.update(
        'business_companies',
        {'name': cleanName},
        where: 'category = ?',
        whereArgs: ['banque'],
      );
    });
  }

  Future<int> closeRefundPreview() async {
    final state = await advance();
    if (state == null || state['status'] != 'active') return 0;
    final equity = BigInt.from(state['equity_minor']! as int);
    final accruedProfit = BigInt.from(state['year_profit_minor']! as int);
    return _safeInt(
      equity + (accruedProfit > BigInt.zero ? accruedProfit : BigInt.zero),
      'Bank close refund',
    );
  }

  Future<int> close() async {
    final state = await advance();
    if (state == null || state['status'] != 'active') return 0;
    final db = await _database();
    var changedBalance = false;
    final amount = await db.transaction((txn) async {
      final rows = await txn.query('bank_company', where: 'id = 1');
      if (rows.isEmpty || rows.single['status'] != 'active') return 0;
      final bank = rows.single;
      final equity = BigInt.from(bank['equity_minor']! as int);
      final profit = BigInt.from(bank['year_profit_minor']! as int);
      final refund = _safeInt(
        equity + (profit > BigInt.zero ? profit : BigInt.zero),
        'Bank close refund',
      );
      final now = _clock();
      if (refund > 0 &&
          !await _move(txn, refund, reference: 'bank:close:$now', nowMs: now)) {
        throw StateError(
          'Le remboursement de clôture ne peut pas être crédité.',
        );
      }
      await txn.update('bank_company', {'status': 'closed'}, where: 'id = 1');
      await txn.delete(
        'business_companies',
        where: 'category = ?',
        whereArgs: ['banque'],
      );
      await _recordBankEvent(
        txn,
        type: 'closed',
        amount: refund,
        balanceAfter: equity.toInt(),
        note:
            'Clôture : remboursement limité aux fonds propres et bénéfices courus.',
        atMs: now,
      );
      changedBalance = refund > 0;
      return refund;
    });
    if (changedBalance) AccountBalanceEvents.notify();
    return amount;
  }
}
