import 'dart:math' as math;

import 'package:sqflite/sqflite.dart';

import '../../../../core/database/daos/business_dao.dart';
import '../../../../core/database/database_constants.dart';
import '../../../../core/engine/account_balance_events.dart';
import '../../../investissement/bourse/catalog/stock_definition.dart';
import '../../../investissement/bourse/data/market_session.dart';
import '../rules/holding_config.dart';
import '../rules/holding_rules.dart';
import 'holding_models.dart';

class HoldingDao {
  HoldingDao({
    required this.catalog,
    required this.databaseProvider,
    int Function()? clock,
  }) : _now = clock ?? (() => DateTime.now().millisecondsSinceEpoch);

  final List<StockDefinition> catalog;
  final Future<Database> Function() databaseProvider;
  final int Function() _now;
  final BusinessDao _businessDao = const BusinessDao();

  Future<HoldingSnapshot> read() async {
    final db = await databaseProvider();
    var balanceChanged = false;
    final snapshot = await db.transaction((txn) async {
      final now = _now();
      final before = await _account(txn, DatabaseConstants.accountStocks);
      await _reconcileSealState(txn, now);
      await _advance(txn, now);
      balanceChanged =
          before != await _account(txn, DatabaseConstants.accountStocks);
      return _read(txn, now);
    });
    if (balanceChanged) AccountBalanceEvents.notify();
    return snapshot;
  }

  Future<void> _pauseAcquisition(
    Transaction txn, {
    required int now,
    required int acquired,
    required int duration,
    required String ticker,
    required BigInt amountMinor,
    required int reserveMinor,
    required String note,
  }) async {
    final adjustedStart = now - acquired * duration ~/ HoldingConfig.topCount;
    await txn.update('holding_state', {
      'status': 'en_pause',
      'pause_started_at_ms': now,
      'stage_started_at_ms': adjustedStart,
      'stage_ends_at_ms': adjustedStart + duration,
      'updated_at_ms': now,
    }, where: 'id = 1');
    await _insertLedger(
      txn,
      type: 'acquisition_paused',
      direction: 'information',
      amount: _sqliteInt(amountMinor),
      balanceAfter: BigInt.from(reserveMinor),
      ticker: ticker,
      note: note,
      atMs: now,
    );
  }

  Future<HoldingActionResult> create(String name) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty || normalizedName.length > 40) {
      return HoldingActionResult.invalidName;
    }
    final db = await databaseProvider();
    return db.transaction((txn) async {
      final now = _now();
      final existing = await _businessDao.holdingState(txn);
      if (existing != null) return HoldingActionResult.alreadyExists;
      final slotRows = await txn.query(
        'business_state',
        columns: const ['slots_owned'],
        where: 'id = 1',
      );
      if (slotRows.isEmpty) throw StateError('Emplacements Business absents.');
      final companyCountRows = await txn.rawQuery(
        'SELECT COUNT(*) AS company_count FROM business_companies',
      );
      final companyCount = companyCountRows.single['company_count']! as int;
      final slotsOwned = slotRows.single['slots_owned']! as int;
      if (companyCount >= slotsOwned) {
        return HoldingActionResult.noSlotAvailable;
      }
      final companies = await _companies(txn);
      final targets = HoldingRules.topTargets(companies);
      if (targets.length != HoldingConfig.topCount) {
        return HoldingActionResult.conditionsNotMet;
      }
      final accountRows = await txn.query(
        'bank_accounts',
        where: 'id IN (?, ?)',
        whereArgs: [
          DatabaseConstants.accountStocks,
          DatabaseConstants.accountBusiness,
        ],
      );
      final balances = {
        for (final row in accountRows)
          row['id']! as String: row['balance_minor']! as int,
      };
      final stockBalance = balances[DatabaseConstants.accountStocks];
      final businessBalance = balances[DatabaseConstants.accountBusiness];
      if (stockBalance == null || businessBalance == null) {
        throw StateError('Compte nécessaire à la Holding introuvable.');
      }
      final conditions = HoldingRules.conditions(
        topCompanies: targets,
        stockCashMinor: stockBalance,
        businessCashMinor: businessBalance,
        holdingExists: false,
      );
      if (!conditions.canCreate) {
        return HoldingActionResult.conditionsNotMet;
      }
      final budget = conditions.stockCashRequiredMinor;
      if (budget > BigInt.from(stockBalance)) {
        return HoldingActionResult.insufficientFunds;
      }
      final start = now;
      final end = start + HoldingConfig.stageDurationMs(0);
      await txn.rawUpdate(
        'UPDATE bank_accounts SET balance_minor = balance_minor - ? WHERE id = ?',
        [_sqliteInt(budget), DatabaseConstants.accountStocks],
      );
      await txn.insert('holding_state', {
        'id': 1,
        'name': normalizedName,
        'current_stage': 0,
        'status': 'en_cours',
        'stage_started_at_ms': start,
        'stage_ends_at_ms': end,
        'pause_started_at_ms': null,
        'reserved_budget_minor': _sqliteInt(budget),
        'remaining_reserve_minor': _sqliteInt(budget),
        'cash_minor': 0,
        'realized_gains_minor': 0,
        'realized_losses_minor': 0,
        'fees_minor': 0,
        'dividends_total_minor': 0,
        'acquisition_cost_minor': 0,
        'created_at_ms': now,
        'updated_at_ms': now,
      });
      await txn.insert('business_companies', {
        'id': 'holding',
        'category': 'holding',
        'name': normalizedName,
        'created_at_ms': now,
      });
      for (var index = 0; index < targets.length; index++) {
        final company = targets[index];
        await txn.insert('holding_targets', {
          'ticker': company.ticker,
          'rank': index + 1,
          'total_shares': company.totalShares,
          'float_shares': company.floatShares,
          'min_required_shares': HoldingRules.minRequiredShares(
            company.floatShares,
          ),
          'already_owned_shares': company.ownedShares.clamp(
            0,
            company.floatShares,
          ),
          'ref_price_minor': company.currentPriceMinor,
          'acquired_cost_minor': 0,
          'status': 'en_attente',
          'sealed_at_ms': null,
        });
      }
      await _insertLedger(
        txn,
        type: 'reserve',
        direction: 'debit',
        amount: _sqliteInt(budget),
        balanceAfter: budget,
        note: 'Budget initial réservé depuis le Compte Titres.',
        atMs: now,
      );
      return HoldingActionResult.success;
    });
  }

  Future<HoldingActionResult> resume() async {
    final db = await databaseProvider();
    return db.transaction((txn) async {
      final state = await _businessDao.holdingState(txn);
      if (state == null || state['status'] != 'en_pause') {
        return HoldingActionResult.notPaused;
      }
      final now = _now();
      final targets = await txn.query(
        'holding_targets',
        where: "status = 'en_attente'",
        orderBy: 'rank',
        limit: 1,
      );
      if (targets.isEmpty) return HoldingActionResult.unavailable;
      final next = targets.single;
      final ticker = next['ticker']! as String;
      final marketRows = await txn.query(
        'market_state',
        columns: const ['price_minor', 'available_shares'],
        where: 'ticker = ?',
        whereArgs: [ticker],
      );
      if (marketRows.isEmpty) return HoldingActionResult.unavailable;
      final market = marketRows.single;
      final price = market['price_minor']! as int;
      final positions = await txn.query(
        'stock_positions',
        columns: const ['quantity', 'average_cost_minor'],
        where: 'ticker = ?',
        whereArgs: [ticker],
      );
      final owned = positions.isEmpty
          ? 0
          : positions.single['quantity']! as int;
      final missing = math.max(0, (next['float_shares']! as int) - owned);
      final available = market['available_shares']! as int;
      if (missing > available) {
        return HoldingActionResult.unavailable;
      }
      final cost = BigInt.from(price) * BigInt.from(missing);
      final reserve = BigInt.from(state['remaining_reserve_minor']! as int);
      final topUp = cost > reserve ? cost - reserve : BigInt.zero;
      await _cancelOpenOrders(txn, ticker, now);
      final accounts = await txn.query(
        'bank_accounts',
        columns: const ['balance_minor'],
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountStocks],
      );
      final accountBalance = accounts.single['balance_minor']! as int;
      if (topUp > BigInt.from(accountBalance)) {
        return HoldingActionResult.insufficientFunds;
      }
      if (topUp > BigInt.zero) {
        await txn.rawUpdate(
          'UPDATE bank_accounts SET balance_minor = balance_minor - ? WHERE id = ?',
          [_sqliteInt(topUp), DatabaseConstants.accountStocks],
        );
        await _insertLedger(
          txn,
          type: 'reserve_top_up',
          direction: 'debit',
          amount: _sqliteInt(topUp),
          balanceAfter: reserve + topUp,
          ticker: ticker,
          note: 'Complément de réserve avant reprise des acquisitions.',
          atMs: now,
        );
      }
      if (missing > 0) {
        final totalShares = owned + missing;
        final oldCost = positions.isEmpty
            ? BigInt.zero
            : BigInt.from(positions.single['average_cost_minor']! as int) *
                  BigInt.from(owned);
        final averageCost = _sqliteInt(
          (oldCost + cost) ~/ BigInt.from(totalShares),
        );
        await txn.insert('stock_positions', {
          'ticker': ticker,
          'quantity': totalShares,
          'average_cost_minor': averageCost,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        await txn.update(
          'market_state',
          {'available_shares': available - missing},
          where: 'ticker = ?',
          whereArgs: [ticker],
        );
        await txn.insert('stock_ledger', {
          'ticker': ticker,
          'quantity': missing,
          'price_minor': price,
          'fees_minor': 0,
          'side': 'buy',
          'created_at': now,
          'credited_minor': 0,
          'capped_minor': 0,
        });
      }
      final remainingReserve = reserve + topUp - cost;
      final acquired = (await txn.query(
        'holding_targets',
        where: "status = 'scelle' OR ticker = ?",
        whereArgs: [ticker],
      )).length;
      final adjustedStart =
          now -
          acquired * HoldingConfig.stageDurationMs(0) ~/ HoldingConfig.topCount;
      await txn.insert('holding_sealed_positions', {
        'ticker': ticker,
        'sealed_at_ms': now,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      await txn.update(
        'holding_targets',
        {
          'status': 'scelle',
          'acquired_cost_minor': _sqliteInt(cost),
          'sealed_at_ms': now,
        },
        where: 'ticker = ?',
        whereArgs: [ticker],
      );
      await _insertLedger(
        txn,
        type: 'acquisition',
        direction: 'debit',
        amount: _sqliteInt(cost),
        balanceAfter: remainingReserve,
        ticker: ticker,
        note: 'Acquisition au cours courant et scellement à la reprise.',
        atMs: now,
      );
      await txn.update('holding_state', {
        'status': 'en_cours',
        'pause_started_at_ms': null,
        'stage_started_at_ms': adjustedStart,
        'stage_ends_at_ms': adjustedStart + HoldingConfig.stageDurationMs(0),
        'reserved_budget_minor': _sqliteInt(
          BigInt.from(state['reserved_budget_minor']! as int) + topUp,
        ),
        'remaining_reserve_minor': _sqliteInt(remainingReserve),
        'acquisition_cost_minor': _sqliteInt(
          BigInt.from(state['acquisition_cost_minor']! as int) + cost,
        ),
        'updated_at_ms': now,
      }, where: 'id = 1');
      return HoldingActionResult.success;
    });
  }

  Future<HoldingActionResult> rename(String name) async {
    final normalized = name.trim();
    if (normalized.isEmpty || normalized.length > 40) {
      return HoldingActionResult.invalidName;
    }
    final db = await databaseProvider();
    return db.transaction((txn) async {
      final state = await _businessDao.holdingState(txn);
      if (state == null || state['status'] == 'cloturee') {
        return HoldingActionResult.unavailable;
      }
      final rows = await txn.query(
        'bank_accounts',
        columns: const ['balance_minor'],
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountBusiness],
      );
      final balance = rows.single['balance_minor']! as int;
      if (balance < HoldingConfig.renameFeeMinor) {
        return HoldingActionResult.insufficientFunds;
      }
      final now = _now();
      final remaining = balance - HoldingConfig.renameFeeMinor;
      await txn.update(
        'bank_accounts',
        {'balance_minor': remaining},
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountBusiness],
      );
      await txn.update('holding_state', {
        'name': normalized,
        'fees_minor': _sqliteInt(
          BigInt.from(state['fees_minor']! as int) +
              BigInt.from(HoldingConfig.renameFeeMinor),
        ),
        'updated_at_ms': now,
      }, where: 'id = 1');
      await txn.update(
        'business_companies',
        {'name': normalized},
        where: 'category = ?',
        whereArgs: ['holding'],
      );
      await _insertLedger(
        txn,
        type: 'rename_fee',
        direction: 'debit',
        amount: HoldingConfig.renameFeeMinor,
        balanceAfter: BigInt.from(remaining),
        note: 'Frais de changement de nom débités du Compte Business.',
        atMs: now,
      );
      return HoldingActionResult.success;
    });
  }

  Future<HoldingActionResult> close() async {
    final db = await databaseProvider();
    return db.transaction((txn) async {
      final state = await _businessDao.holdingState(txn);
      if (state == null || state['status'] == 'cloturee') {
        return HoldingActionResult.unavailable;
      }
      final now = _now();
      final cash = BigInt.from(state['cash_minor']! as int);
      final businessRows = await txn.query(
        'bank_accounts',
        columns: const ['balance_minor'],
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountBusiness],
      );
      final businessBalance = BigInt.from(
        businessRows.single['balance_minor']! as int,
      );
      final businessCredit = cash;
      await txn.update(
        'bank_accounts',
        {'balance_minor': _sqliteInt(businessBalance + businessCredit)},
        where: 'id = ?',
        whereArgs: [DatabaseConstants.accountBusiness],
      );
      if (cash > BigInt.zero) {
        await _insertLedger(
          txn,
          type: 'closure_cash',
          direction: 'credit',
          amount: _sqliteInt(cash),
          balanceAfter: BigInt.zero,
          note: 'Trésorerie Holding versée au Compte Business à la clôture.',
          atMs: now,
        );
      }
      final unusedReserve = state['remaining_reserve_minor']! as int;
      if (unusedReserve > 0) {
        final stockRows = await txn.query(
          'bank_accounts',
          columns: const ['balance_minor'],
          where: 'id = ?',
          whereArgs: [DatabaseConstants.accountStocks],
        );
        final stockBalance = stockRows.single['balance_minor']! as int;
        await txn.rawUpdate(
          'UPDATE bank_accounts SET balance_minor = balance_minor + ? WHERE id = ?',
          [unusedReserve, DatabaseConstants.accountStocks],
        );
        await _insertLedger(
          txn,
          type: 'closure_reserve_return',
          direction: 'credit',
          amount: unusedReserve,
          balanceAfter: BigInt.from(stockBalance + unusedReserve),
          note: 'Réserve non dépensée restituée au Compte Titres.',
          atMs: now,
        );
      }
      await txn.delete('holding_sealed_positions');
      await txn.delete(
        'business_companies',
        where: 'category = ?',
        whereArgs: ['holding'],
      );
      await txn.update('holding_state', {
        'status': 'cloturee',
        'cash_minor': 0,
        'remaining_reserve_minor': 0,
        'stage_ends_at_ms': null,
        'updated_at_ms': now,
      }, where: 'id = 1');
      return HoldingActionResult.success;
    });
  }

  Future<Set<String>> advanceMarketTick(
    Transaction txn,
    MarketSession session,
    int atMs,
  ) async {
    await _reconcileSealState(txn, atMs);
    session.sealedTickers.addAll(
      (await txn.query(
        'holding_sealed_positions',
        columns: const ['ticker'],
      )).map((row) => row['ticker']! as String),
    );
    final newlySealed = <String>{};
    var state = await _businessDao.holdingState(txn);
    if (state == null || state['status'] != 'en_cours') return newlySealed;

    var stage = state['current_stage']! as int;
    var started = state['stage_started_at_ms']! as int;
    var ends = state['stage_ends_at_ms'] as int?;
    if (stage == 0) {
      final duration = HoldingConfig.stageDurationMs(0);
      final due = HoldingRules.dueAcquisitions(
        elapsedMs: atMs - started,
        durationMs: duration,
        totalTargets: HoldingConfig.topCount,
      );
      final acquiredRows = await txn.query(
        'holding_targets',
        where: "status = 'scelle'",
      );
      var acquired = acquiredRows.length;
      final dueRows = await txn.query(
        'holding_targets',
        where: "status = 'en_attente'",
        orderBy: 'rank',
        limit: math.max(0, due - acquired),
      );
      var reserve = state['remaining_reserve_minor']! as int;
      for (final target in dueRows) {
        final ticker = target['ticker']! as String;
        final asset = session.assets[ticker];
        if (asset == null) {
          await _pauseAcquisition(
            txn,
            now: atMs,
            acquired: acquired,
            duration: duration,
            ticker: ticker,
            amountMinor: BigInt.zero,
            reserveMinor: reserve,
            note:
                'Cours indisponible pour $ticker ; acquisition mise en pause.',
          );
          return newlySealed;
        }
        final holding = session.holdings[ticker];
        final owned = holding?.quantity ?? 0;
        final missing = math.max(0, (target['float_shares']! as int) - owned);
        final price = asset.state.priceMinor;
        final cost = BigInt.from(price) * BigInt.from(missing);
        if (cost > BigInt.from(reserve)) {
          await _pauseAcquisition(
            txn,
            now: atMs,
            acquired: acquired,
            duration: duration,
            ticker: ticker,
            amountMinor: cost - BigInt.from(reserve),
            reserveMinor: reserve,
            note:
                'Fonds insuffisants pour acquérir $ticker au cours de '
                '${HoldingRules.exactLira(BigInt.from(price))}. '
                '[cours_minor=$price]',
          );
          return newlySealed;
        }
        if (missing > asset.available) {
          await _pauseAcquisition(
            txn,
            now: atMs,
            acquired: acquired,
            duration: duration,
            ticker: ticker,
            amountMinor: BigInt.zero,
            reserveMinor: reserve,
            note:
                'Parts insuffisantes pour $ticker au cours de '
                '${HoldingRules.exactLira(BigInt.from(price))} : '
                '$missing manquantes, ${asset.available} disponibles. '
                '[cours_minor=$price]',
          );
          return newlySealed;
        }
        if (missing > 0) {
          session.acquireForHolding(
            ticker: ticker,
            quantity: missing,
            priceMinor: price,
            atMs: atMs,
          );
        }
        session.cancelSealedOrders(ticker, atMs);
        final costMinor = _sqliteInt(cost);
        reserve -= costMinor;
        await txn.insert('holding_sealed_positions', {
          'ticker': ticker,
          'sealed_at_ms': atMs,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        await txn.update(
          'holding_targets',
          {
            'status': 'scelle',
            'acquired_cost_minor': costMinor,
            'sealed_at_ms': atMs,
          },
          where: 'ticker = ?',
          whereArgs: [ticker],
        );
        await txn.update('holding_state', {
          'remaining_reserve_minor': reserve,
          'acquisition_cost_minor': _sqliteInt(
            BigInt.from(state!['acquisition_cost_minor']! as int) + cost,
          ),
          'updated_at_ms': atMs,
        }, where: 'id = 1');
        await _insertLedger(
          txn,
          type: 'acquisition',
          direction: 'debit',
          amount: costMinor,
          balanceAfter: BigInt.from(reserve),
          ticker: ticker,
          note: 'Acquisition au cours du tick et scellement immédiat.',
          atMs: atMs,
        );
        newlySealed.add(ticker);
        acquired++;
        state = (await _businessDao.holdingState(txn))!;
      }

      state = (await _businessDao.holdingState(txn))!;
      final remainingTargets = await txn.query(
        'holding_targets',
        where: "status != 'scelle'",
      );
      ends = state['stage_ends_at_ms'] as int?;
      if (remainingTargets.isEmpty && ends != null && atMs >= ends) {
        started = ends;
        final leftover = state['remaining_reserve_minor']! as int;
        await txn.update('holding_state', {
          'current_stage': 1,
          'status': 'en_cours',
          'stage_started_at_ms': started,
          'stage_ends_at_ms': started + HoldingConfig.stageDurationMs(1),
          'updated_at_ms': atMs,
        }, where: 'id = 1');
        if (leftover > 0) {
          await _insertLedger(
            txn,
            type: 'reserve_retained',
            direction: 'information',
            amount: leftover,
            balanceAfter: BigInt.from(leftover),
            note:
                'Réserve non dépensée conservée pour restitution à la clôture.',
            atMs: atMs,
          );
        }
        stage = 1;
        ends = started + HoldingConfig.stageDurationMs(1);
      } else {
        return newlySealed;
      }
    }

    while (stage < 5 && ends != null && atMs >= ends) {
      stage++;
      started = ends;
      ends = stage == 5 ? null : started + HoldingConfig.stageDurationMs(stage);
      await txn.update('holding_state', {
        'current_stage': stage,
        'status': stage == 5 ? 'active' : 'en_cours',
        'stage_started_at_ms': started,
        'stage_ends_at_ms': ends,
        'updated_at_ms': atMs,
      }, where: 'id = 1');
    }
    return newlySealed;
  }

  Future<HoldingSnapshot> _read(DatabaseExecutor db, int now) async {
    final companies = await _companies(db);
    final top = HoldingRules.topTargets(companies);
    final state = await _businessDao.holdingState(db);
    final stockAccount = await _account(db, DatabaseConstants.accountStocks);
    final businessAccount = await _account(
      db,
      DatabaseConstants.accountBusiness,
    );
    final targetRows = state == null
        ? const <Map<String, Object?>>[]
        : await db.query('holding_targets', orderBy: 'rank');
    final currentByTicker = {
      for (final company in companies) company.ticker: company,
    };
    final targets = <HoldingTargetSnapshot>[
      for (final row in targetRows)
        HoldingTargetSnapshot(
          ticker: row['ticker']! as String,
          rank: row['rank']! as int,
          totalShares: row['total_shares']! as int,
          floatShares: row['float_shares']! as int,
          minRequiredShares: row['min_required_shares']! as int,
          alreadyOwnedShares: row['already_owned_shares']! as int,
          refPriceMinor: row['ref_price_minor']! as int,
          currentPriceMinor:
              currentByTicker[row['ticker']! as String]?.currentPriceMinor ??
              row['ref_price_minor']! as int,
          acquiredCostMinor: row['acquired_cost_minor']! as int,
          sealed: row['status'] == 'scelle',
        ),
    ];
    final sealedRows = await db.query('holding_sealed_positions');
    final sealedTickers = sealedRows
        .map((row) => row['ticker']! as String)
        .toSet();
    final pauseRows = state?['status'] == 'en_pause'
        ? await db.query(
            'holding_ledger',
            columns: const ['ticker', 'note'],
            where: "event_type = 'acquisition_paused'",
            orderBy: 'id DESC',
            limit: 1,
          )
        : const <Map<String, Object?>>[];
    final pauseTicker = pauseRows.isEmpty
        ? null
        : pauseRows.single['ticker'] as String?;
    final pauseNote = pauseRows.isEmpty
        ? null
        : pauseRows.single['note'] as String?;
    final pausePriceMatch = pauseNote == null
        ? null
        : RegExp(r'\[cours_minor=(\d+)\]').firstMatch(pauseNote);
    final pausePrice = pausePriceMatch == null
        ? null
        : int.tryParse(pausePriceMatch.group(1)!);
    final displayPauseNote = pauseNote?.replaceAll(
      RegExp(r' ?\[cours_minor=\d+\]'),
      '',
    );
    final currentTargets = state == null
        ? targets
        : [
            for (final target in targets)
              HoldingTargetSnapshot(
                ticker: target.ticker,
                rank: target.rank,
                totalShares: target.totalShares,
                floatShares: target.floatShares,
                minRequiredShares: target.minRequiredShares,
                alreadyOwnedShares: target.alreadyOwnedShares,
                refPriceMinor: target.refPriceMinor,
                currentPriceMinor: target.currentPriceMinor,
                acquiredCostMinor: target.acquiredCostMinor,
                sealed: sealedTickers.contains(target.ticker),
              ),
          ];
    return HoldingSnapshot(
      topCompanies: top,
      targets: currentTargets,
      stockCashMinor: stockAccount,
      businessCashMinor: businessAccount,
      holdingExists: state != null,
      name: state?['name'] as String?,
      currentStage: state?['current_stage'] as int?,
      status: state?['status'] as String?,
      stageStartedAtMs: state?['stage_started_at_ms'] as int?,
      stageEndsAtMs: state?['stage_ends_at_ms'] as int?,
      reserveMinor: state?['remaining_reserve_minor'] as int? ?? 0,
      cashMinor: state?['cash_minor'] as int? ?? 0,
      realizedGainsMinor: state?['realized_gains_minor'] as int? ?? 0,
      realizedLossesMinor: state?['realized_losses_minor'] as int? ?? 0,
      feesMinor: state?['fees_minor'] as int? ?? 0,
      dividendsTotalMinor: state?['dividends_total_minor'] as int? ?? 0,
      acquisitionCostMinor: state?['acquisition_cost_minor'] as int? ?? 0,
      nowMs: now,
      pauseTicker: pauseTicker,
      pausePriceMinor: pausePrice,
      pauseNote: displayPauseNote,
    );
  }

  Future<void> _reconcileSealState(DatabaseExecutor db, int now) async {
    final state = await _businessDao.holdingState(db);
    if (state == null || state['status'] == 'cloturee') return;
    final targetRows = await db.query('holding_targets');
    final sealedRows = await db.query('holding_sealed_positions');
    final sealedAtByTicker = {
      for (final row in sealedRows)
        row['ticker']! as String: row['sealed_at_ms']! as int,
    };
    final sealedTickers = {
      for (final row in sealedRows) row['ticker']! as String,
    };
    for (final target in targetRows) {
      final ticker = target['ticker']! as String;
      final targetSealed = target['status'] == 'scelle';
      final positionSealed = sealedTickers.contains(ticker);
      if (targetSealed == positionSealed) continue;

      await _insertLedger(
        db,
        type: 'seal_state_reconciled',
        direction: 'information',
        amount: 0,
        balanceAfter: BigInt.from(state['remaining_reserve_minor']! as int),
        ticker: ticker,
        note: positionSealed
            ? 'Divergence réparée : position scellée répercutée dans holding_targets.'
            : 'Divergence réparée : cible scellée ajoutée à holding_sealed_positions.',
        atMs: now,
      );
      if (positionSealed) {
        await db.update(
          'holding_targets',
          {'status': 'scelle', 'sealed_at_ms': sealedAtByTicker[ticker] ?? now},
          where: 'ticker = ?',
          whereArgs: [ticker],
        );
      } else {
        await db.insert('holding_sealed_positions', {
          'ticker': ticker,
          'sealed_at_ms': target['sealed_at_ms'] as int? ?? now,
        });
        sealedTickers.add(ticker);
      }
    }
  }

  Future<List<HoldingCompanyShare>> _companies(DatabaseExecutor db) async {
    final marketRows = await db.query(
      'market_state',
      columns: const ['ticker', 'price_minor', 'float_shares'],
    );
    final market = {
      for (final row in marketRows)
        row['ticker']! as String: (
          row['price_minor']! as int,
          row['float_shares']! as int,
        ),
    };
    final positionRows = await db.query(
      'stock_positions',
      columns: const ['ticker', 'quantity'],
    );
    final owned = {
      for (final row in positionRows)
        row['ticker']! as String: row['quantity']! as int,
    };
    final companies = <HoldingCompanyShare>[];
    for (final stock in catalog) {
      final state = market[stock.ticker];
      companies.add(
        HoldingCompanyShare(
          ticker: stock.ticker,
          totalShares: stock.totalShares,
          floatShares: state?.$2 ?? stock.floatShares,
          currentPriceMinor: state?.$1 ?? stock.initialPriceMinor,
          ownedShares: owned[stock.ticker] ?? 0,
          dividendYieldBps: stock.dividendYieldBps,
        ),
      );
    }
    return companies;
  }

  Future<int> _account(DatabaseExecutor db, String id) async {
    final rows = await db.query(
      'bank_accounts',
      columns: const ['balance_minor'],
      where: 'id = ?',
      whereArgs: [id],
    );
    if (rows.isEmpty) throw StateError('Compte bancaire absent : $id');
    return rows.single['balance_minor']! as int;
  }

  Future<void> _advance(Transaction txn, int now) async {
    var state = await _businessDao.holdingState(txn);
    if (state == null ||
        state['status'] != 'en_cours' ||
        (state['current_stage']! as int) >= 5) {
      return;
    }
    var stage = state['current_stage']! as int;
    var started = state['stage_started_at_ms']! as int;
    var ends = state['stage_ends_at_ms'] as int?;
    var reserve = state['remaining_reserve_minor']! as int;
    if (stage == 0) {
      final duration = HoldingConfig.stageDurationMs(0);
      final due = HoldingRules.dueAcquisitions(
        elapsedMs: now - started,
        durationMs: duration,
        totalTargets: HoldingConfig.topCount,
      );
      final acquiredRows = await txn.query(
        'holding_targets',
        where: "status = 'scelle'",
      );
      var acquired = acquiredRows.length;
      final dueRows = await txn.query(
        'holding_targets',
        where: "status = 'en_attente'",
        orderBy: 'rank',
        limit: math.max(0, due - acquired),
      );
      for (final target in dueRows) {
        final ticker = target['ticker']! as String;
        final marketRows = await txn.query(
          'market_state',
          columns: const ['price_minor', 'available_shares'],
          where: 'ticker = ?',
          whereArgs: [ticker],
        );
        if (marketRows.isEmpty) {
          await _pauseAcquisition(
            txn,
            now: now,
            acquired: acquired,
            duration: duration,
            ticker: ticker,
            amountMinor: BigInt.zero,
            reserveMinor: reserve,
            note:
                'Cours indisponible pour $ticker ; acquisition mise en pause.',
          );
          return;
        }
        final market = marketRows.single;
        final price = market['price_minor']! as int;
        final sharesRows = await txn.query(
          'stock_positions',
          columns: const ['quantity', 'average_cost_minor'],
          where: 'ticker = ?',
          whereArgs: [ticker],
        );
        final owned = sharesRows.isEmpty
            ? 0
            : sharesRows.single['quantity']! as int;
        final missing = math.max(0, (target['float_shares']! as int) - owned);
        final cost = BigInt.from(price) * BigInt.from(missing);
        if (cost > BigInt.from(reserve)) {
          await _pauseAcquisition(
            txn,
            now: now,
            acquired: acquired,
            duration: duration,
            ticker: ticker,
            amountMinor: cost - BigInt.from(reserve),
            reserveMinor: reserve,
            note:
                'Fonds insuffisants pour acquérir $ticker au cours de '
                '${HoldingRules.exactLira(BigInt.from(price))}. '
                '[cours_minor=$price]',
          );
          return;
        }
        final costInt = _sqliteInt(cost);
        final available = market['available_shares']! as int;
        if (missing > available) {
          await _pauseAcquisition(
            txn,
            now: now,
            acquired: acquired,
            duration: duration,
            ticker: ticker,
            amountMinor: BigInt.zero,
            reserveMinor: reserve,
            note:
                'Parts insuffisantes pour $ticker au cours de '
                '${HoldingRules.exactLira(BigInt.from(price))} : '
                '$missing manquantes, $available disponibles. '
                '[cours_minor=$price]',
          );
          return;
        }
        await _cancelOpenOrders(txn, ticker, now);
        if (missing > 0) {
          final nextShares = owned + missing;
          final oldCost = sharesRows.isEmpty
              ? BigInt.zero
              : BigInt.from(sharesRows.single['average_cost_minor']! as int) *
                    BigInt.from(owned);
          final average = _sqliteInt(
            (oldCost + cost) ~/ BigInt.from(nextShares),
          );
          await txn.insert('stock_positions', {
            'ticker': ticker,
            'quantity': nextShares,
            'average_cost_minor': average,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
          await txn.update(
            'market_state',
            {'available_shares': available - missing},
            where: 'ticker = ?',
            whereArgs: [ticker],
          );
          await txn.insert('stock_ledger', {
            'ticker': ticker,
            'quantity': missing,
            'price_minor': price,
            'fees_minor': 0,
            'side': 'buy',
            'created_at': now,
            'credited_minor': 0,
            'capped_minor': 0,
          });
        }
        await txn.insert('holding_sealed_positions', {
          'ticker': ticker,
          'sealed_at_ms': now,
        });
        await txn.update(
          'holding_targets',
          {
            'status': 'scelle',
            'acquired_cost_minor': costInt,
            'sealed_at_ms': now,
          },
          where: 'ticker = ?',
          whereArgs: [ticker],
        );
        reserve -= costInt;
        final updatedState = await _businessDao.holdingState(txn);
        await txn.update('holding_state', {
          'remaining_reserve_minor': reserve,
          'acquisition_cost_minor': _sqliteInt(
            BigInt.from(updatedState!['acquisition_cost_minor']! as int) + cost,
          ),
          'updated_at_ms': now,
        }, where: 'id = 1');
        await _insertLedger(
          txn,
          type: 'acquisition',
          direction: 'debit',
          amount: costInt,
          balanceAfter: BigInt.from(reserve),
          ticker: ticker,
          note: 'Acquisition au cours courant et scellement immédiat.',
          atMs: now,
        );
        acquired++;
      }
      state = await _businessDao.holdingState(txn);
      final remainingTargets = await txn.query(
        'holding_targets',
        where: "status != 'scelle'",
      );
      if (remainingTargets.isEmpty && ends != null && now >= ends) {
        final stageOneStart = ends;
        final leftover = state!['remaining_reserve_minor']! as int;
        await txn.update('holding_state', {
          'current_stage': 1,
          'status': 'en_cours',
          'stage_started_at_ms': stageOneStart,
          'stage_ends_at_ms': stageOneStart + HoldingConfig.stageDurationMs(1),
          'remaining_reserve_minor': leftover,
          'updated_at_ms': now,
        }, where: 'id = 1');
        if (leftover > 0) {
          await _insertLedger(
            txn,
            type: 'reserve_retained',
            direction: 'information',
            amount: leftover,
            balanceAfter: BigInt.from(leftover),
            note:
                'Réserve non dépensée conservée pour restitution à la clôture.',
            atMs: now,
          );
        }
        stage = 1;
        started = stageOneStart;
        ends = started + HoldingConfig.stageDurationMs(stage);
      } else {
        return;
      }
    }
    while (stage < 5 && ends != null && now >= ends) {
      stage++;
      started = ends;
      ends = stage == 5 ? null : started + HoldingConfig.stageDurationMs(stage);
      await txn.update('holding_state', {
        'current_stage': stage,
        'status': stage == 5 ? 'active' : 'en_cours',
        'stage_started_at_ms': started,
        'stage_ends_at_ms': ends,
        'updated_at_ms': now,
      }, where: 'id = 1');
    }
  }

  Future<void> _cancelOpenOrders(
    Transaction txn,
    String ticker,
    int now,
  ) async {
    final orders = await txn.query(
      'stock_orders',
      where: "ticker = ? AND status IN ('pending', 'partial')",
      whereArgs: [ticker],
    );
    var release = 0;
    for (final order in orders) {
      release += order['reserved_cash_minor']! as int;
      await txn.update(
        'stock_orders',
        {
          'status': 'cancelled',
          'reserved_cash_minor': 0,
          'reserved_shares': 0,
          'updated_at_ms': now,
          'fail_reason': 'sealed_by_holding',
        },
        where: 'id = ?',
        whereArgs: [order['id']],
      );
    }
    if (release > 0) {
      await txn.rawUpdate(
        'UPDATE bank_accounts SET balance_minor = balance_minor + ? WHERE id = ?',
        [release, DatabaseConstants.accountStocks],
      );
    }
  }

  Future<void> _insertLedger(
    DatabaseExecutor db, {
    required String type,
    required String direction,
    required int amount,
    required BigInt balanceAfter,
    required String note,
    required int atMs,
    String? ticker,
  }) => db.insert('holding_ledger', {
    'event_type': type,
    'direction': direction,
    'amount_minor': amount,
    'balance_after_minor': _sqliteInt(balanceAfter),
    'ticker': ticker,
    'note': note,
    'created_at_ms': atMs,
  });

  int _sqliteInt(BigInt value) {
    if (!value.isValidInt) {
      throw RangeError('Montant Holding hors plage SQLite : $value');
    }
    return value.toInt();
  }
}
