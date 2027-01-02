import 'package:sqflite/sqflite.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_constants.dart';
import '../../../../core/engine/account_balance_events.dart';
import '../../../profil/taxes/application/tax_service.dart';
import '../../../profil/taxes/rules/tax_rules.dart';
import 'models/construction_models.dart';
import '../rules/construction_rules.dart';

abstract interface class ConstructionStore {
  Future<ConstructionSnapshot> read({required int nowMs});
  Future<ConstructionOperationResult> foundCompany({
    required String name,
    required int nowMs,
  });
  Future<ConstructionOperationResult> renameCompany({
    required String name,
    required int nowMs,
  });
  Future<ConstructionOperationResult> buyResources({
    required Map<ConstructionResource, int> quantities,
    required int nowMs,
  });
  Future<ConstructionOperationResult> startJob({
    required String buildingId,
    required int nowMs,
  });
  Future<ConstructionOperationResult> sellJob({
    required int jobId,
    required int nowMs,
  });
  Future<int?> closeCompany({required int nowMs});
}

class ConstructionRepository implements ConstructionStore {
  ConstructionRepository({
    required this.catalog,
    Future<Database> Function()? databaseProvider,
  }) : _database = databaseProvider ?? (() => AppDatabase.instance);

  final ConstructionCatalog catalog;
  final Future<Database> Function() _database;

  @override
  Future<ConstructionSnapshot> read({required int nowMs}) async {
    final db = await _database();
    return db.transaction((txn) async {
      final account = await _businessAccount(txn);
      final companyRows = await txn.query(
        'construction_companies',
        where: 'id = 1',
      );
      final company = companyRows.isEmpty
          ? null
          : ConstructionCompany(
              name: companyRows.single['name']! as String,
              startedAtMs: companyRows.single['started_at_ms']! as int,
              capitalizationMinor:
                  companyRows.single['capitalization_minor']! as int,
            );
      var clockRollback = company != null && nowMs < company.startedAtMs;

      final inventoryRows = await txn.query('construction_inventory');
      final inventory = <ConstructionResource, int>{
        for (final resource in ConstructionResource.values) resource: 0,
        for (final row in inventoryRows)
          ConstructionResource.fromId(row['resource_id']! as String):
              row['quantity']! as int,
      };
      final jobs = <ConstructionJob>[];
      var deliveredJobs = 0;
      var gains = BigInt.zero;
      var soldDurationMs = BigInt.zero;
      final jobRows = await txn.query('construction_jobs', orderBy: 'id DESC');
      for (final row in jobRows) {
        final startedAtMs = row['started_at_ms']! as int;
        if (nowMs < startedAtMs) {
          clockRollback = true;
          continue;
        }
        final endsAtMs = row['ends_at_ms']! as int;
        final sold = row['status'] == 'sold';
        if (nowMs >= endsAtMs) deliveredJobs++;
        if (sold) {
          gains += BigInt.from(row['profit_minor']! as int);
          soldDurationMs += BigInt.from(endsAtMs - startedAtMs);
        }
        jobs.add(
          ConstructionJob(
            id: row['id']! as int,
            building: catalog.building(row['building_id']! as String),
            startedAtMs: startedAtMs,
            endsAtMs: endsAtMs,
            costMinor: row['cost_minor']! as int,
            saleMinor: row['sale_minor']! as int,
            profitMinor: row['profit_minor']! as int,
            sold: sold,
          ),
        );
      }
      final averageProfitPerHour = soldDurationMs == BigInt.zero
          ? BigInt.zero
          : gains * BigInt.from(Duration.millisecondsPerHour) ~/ soldDurationMs;
      return ConstructionSnapshot(
        nowMs: nowMs,
        balanceMinor: account['balance_minor']! as int,
        inventory: Map.unmodifiable(inventory),
        jobs: List.unmodifiable(jobs),
        deliveredJobs: deliveredJobs,
        totalGainsMinor: _toInt(gains),
        averageProfitPerHourMinor: _toInt(averageProfitPerHour),
        company: company,
        clockRollback: clockRollback,
      );
    });
  }

  @override
  Future<ConstructionOperationResult> foundCompany({
    required String name,
    required int nowMs,
  }) async {
    final db = await _database();
    final result = await db.transaction((txn) async {
      final existing = await txn.query(
        'construction_companies',
        columns: const ['id'],
        where: 'id = 1',
      );
      if (existing.isNotEmpty) {
        return ConstructionOperationResult.alreadyExists;
      }
      final slots = await txn.query(
        'business_state',
        columns: const ['slots_owned'],
        where: 'id = 1',
      );
      if (slots.isEmpty) throw StateError('Emplacements Business absents.');
      final companies = await txn.query(
        'business_companies',
        columns: const ['id'],
      );
      if (companies.length >= (slots.single['slots_owned']! as int)) {
        return ConstructionOperationResult.noSlots;
      }
      final profile = await txn.query(
        'game_profile',
        columns: const ['player_name'],
        where: 'id = 1',
      );
      if (profile.isEmpty) throw StateError('Profil joueur absent.');
      final playerName = profile.single['player_name']! as String;
      final cleanName = _cleanName(name);
      if (cleanName == null && name.trim().isNotEmpty) {
        return ConstructionOperationResult.invalidInput;
      }
      final companyName = cleanName ?? 'Construction de $playerName';
      final result = await _post(
        txn,
        type: 'founding',
        amountMinor: catalog.creationCostMinor,
        direction: 'debit',
        nowMs: nowMs,
      );
      if (result != ConstructionOperationResult.success) return result;
      await txn.insert('construction_companies', {
        'id': 1,
        'name': companyName,
        'started_at_ms': nowMs,
        'capitalization_minor': catalog.creationCostMinor,
      });
      await txn.insert('business_companies', {
        'id': 'construction',
        'category': 'construction',
        'name': companyName,
        'created_at_ms': nowMs,
      });
      return ConstructionOperationResult.success;
    });
    if (result == ConstructionOperationResult.success) {
      AccountBalanceEvents.notify();
    }
    return result;
  }

  @override
  Future<ConstructionOperationResult> renameCompany({
    required String name,
    required int nowMs,
  }) async {
    final cleanName = _cleanName(name);
    if (cleanName == null) return ConstructionOperationResult.invalidInput;
    final db = await _database();
    final result = await db.transaction((txn) async {
      final company = await _company(txn);
      if (company == null) return ConstructionOperationResult.notFound;
      if (nowMs < (company['started_at_ms']! as int)) {
        return ConstructionOperationResult.clockRollback;
      }
      final result = await _post(
        txn,
        type: 'rename',
        amountMinor: catalog.renameCostMinor,
        direction: 'debit',
        nowMs: nowMs,
      );
      if (result != ConstructionOperationResult.success) return result;
      await txn.update('construction_companies', {
        'name': cleanName,
      }, where: 'id = 1');
      await txn.update(
        'business_companies',
        {'name': cleanName},
        where: 'id = ?',
        whereArgs: ['construction'],
      );
      return ConstructionOperationResult.success;
    });
    if (result == ConstructionOperationResult.success) {
      AccountBalanceEvents.notify();
    }
    return result;
  }

  @override
  Future<ConstructionOperationResult> buyResources({
    required Map<ConstructionResource, int> quantities,
    required int nowMs,
  }) async {
    if (quantities.isEmpty ||
        quantities.values.any((quantity) => quantity < 0) ||
        quantities.values.every((quantity) => quantity == 0)) {
      return ConstructionOperationResult.invalidInput;
    }
    final costs = <ConstructionResource, BigInt>{
      for (final entry in quantities.entries)
        if (entry.value > 0)
          entry.key:
              BigInt.from(catalog.unitPriceMinor(entry.key)) *
              BigInt.from(entry.value),
    };
    final totalCost = costs.values.fold<BigInt>(
      BigInt.zero,
      (sum, amount) => sum + amount,
    );
    if (!totalCost.isValidInt) {
      return ConstructionOperationResult.invalidInput;
    }
    final db = await _database();
    final result = await db.transaction((txn) async {
      final company = await _company(txn);
      if (company == null) return ConstructionOperationResult.notFound;
      if (nowMs < (company['started_at_ms']! as int)) {
        return ConstructionOperationResult.clockRollback;
      }
      final balance = (await _businessAccount(txn))['balance_minor']! as int;
      if (totalCost > BigInt.from(balance)) {
        return ConstructionOperationResult.insufficientFunds;
      }
      final inventoryRows = await txn.query('construction_inventory');
      final inventory = {
        for (final row in inventoryRows)
          ConstructionResource.fromId(row['resource_id']! as String):
              row['quantity']! as int,
      };
      for (final entry in quantities.entries) {
        final next =
            BigInt.from(inventory[entry.key]!) + BigInt.from(entry.value);
        if (!next.isValidInt) return ConstructionOperationResult.invalidInput;
      }
      for (final entry in costs.entries) {
        final result = await _post(
          txn,
          type: 'resource_purchase',
          amountMinor: entry.value.toInt(),
          direction: 'debit',
          resourceId: entry.key.id,
          quantity: quantities[entry.key],
          nowMs: nowMs,
        );
        if (result != ConstructionOperationResult.success) {
          throw StateError('Le débit des ressources a échoué.');
        }
        await txn.rawUpdate(
          'UPDATE construction_inventory SET quantity = quantity + ? WHERE resource_id = ?',
          [quantities[entry.key], entry.key.id],
        );
      }
      return ConstructionOperationResult.success;
    });
    if (result == ConstructionOperationResult.success) {
      AccountBalanceEvents.notify();
    }
    return result;
  }

  @override
  Future<ConstructionOperationResult> startJob({
    required String buildingId,
    required int nowMs,
  }) async {
    final building = catalog.building(buildingId);
    final db = await _database();
    final result = await db.transaction((txn) async {
      final company = await _company(txn);
      if (company == null) return ConstructionOperationResult.notFound;
      final startedAtMs = company['started_at_ms']! as int;
      if (nowMs < startedAtMs) {
        return ConstructionOperationResult.clockRollback;
      }
      final deliveredRows = await txn.rawQuery(
        'SELECT COUNT(*) AS count FROM construction_jobs WHERE ends_at_ms <= ?',
        [nowMs],
      );
      final delivered = deliveredRows.single['count']! as int;
      final capitalizationMinor = company['capitalization_minor']! as int;
      if (!ConstructionRules.isUnlocked(
        building: building,
        deliveredJobs: delivered,
        capitalizationMinor: capitalizationMinor,
      )) {
        return ConstructionOperationResult.locked;
      }
      final inventoryRows = await txn.query('construction_inventory');
      final inventory = {
        for (final row in inventoryRows)
          row['resource_id']! as String: row['quantity']! as int,
      };
      for (final resource in ConstructionResource.values) {
        if ((inventory[resource.id] ?? 0) < building.quantityFor(resource)) {
          return ConstructionOperationResult.insufficientResources;
        }
      }
      final endsAtMs = ConstructionRules.endAtMs(
        building: building,
        startedAtMs: nowMs,
      );
      final balance = (await _businessAccount(txn))['balance_minor']! as int;
      if (balance < building.siteFeesMinor) {
        return ConstructionOperationResult.insufficientFunds;
      }
      final jobId = await txn.insert('construction_jobs', {
        'building_id': building.id,
        'started_at_ms': nowMs,
        'ends_at_ms': endsAtMs,
        'cost_minor': building.totalCostMinor,
        'sale_minor': building.salePriceMinor,
        'profit_minor': building.profitMinor,
        'status': 'building',
      });
      final charge = await _post(
        txn,
        type: 'site_fee',
        amountMinor: building.siteFeesMinor,
        direction: 'debit',
        jobId: jobId,
        nowMs: nowMs,
      );
      if (charge != ConstructionOperationResult.success) {
        throw StateError('Le débit des frais de chantier a échoué.');
      }
      for (final resource in ConstructionResource.values) {
        final quantity = building.quantityFor(resource);
        if (quantity > 0) {
          await txn.rawUpdate(
            'UPDATE construction_inventory SET quantity = quantity - ? WHERE resource_id = ?',
            [quantity, resource.id],
          );
        }
      }
      return ConstructionOperationResult.success;
    });
    if (result == ConstructionOperationResult.success) {
      AccountBalanceEvents.notify();
    }
    return result;
  }

  @override
  Future<ConstructionOperationResult> sellJob({
    required int jobId,
    required int nowMs,
  }) async {
    final db = await _database();
    final result = await db.transaction((txn) async {
      final company = await _company(txn);
      if (company == null) return ConstructionOperationResult.notFound;
      if (nowMs < (company['started_at_ms']! as int)) {
        return ConstructionOperationResult.clockRollback;
      }
      final rows = await txn.query(
        'construction_jobs',
        where: 'id = ? AND status = ?',
        whereArgs: [jobId, 'building'],
      );
      if (rows.isEmpty) return ConstructionOperationResult.notFound;
      final job = rows.single;
      if (nowMs < (job['started_at_ms']! as int)) {
        return ConstructionOperationResult.clockRollback;
      }
      if (nowMs < (job['ends_at_ms']! as int)) {
        return ConstructionOperationResult.notReady;
      }
      final amount = job['sale_minor']! as int;
      final result = await _post(
        txn,
        type: 'sale',
        amountMinor: amount,
        direction: 'credit',
        jobId: jobId,
        nowMs: nowMs,
      );
      if (result != ConstructionOperationResult.success) return result;
      await txn.update(
        'construction_jobs',
        {'status': 'sold'},
        where: 'id = ?',
        whereArgs: [jobId],
      );
      await txn.rawUpdate(
        'UPDATE construction_companies SET capitalization_minor = capitalization_minor + ? WHERE id = 1',
        [job['profit_minor']! as int],
      );
      await TaxService.recordTaxableEvent(
        txn,
        source: TaxSource.construction,
        reference: 'construction-job:$jobId',
        description: 'Bénéfice réalisé à la vente du chantier $jobId',
        amountMinor: job['profit_minor']! as int,
        atMs: nowMs,
      );
      return ConstructionOperationResult.success;
    });
    if (result == ConstructionOperationResult.success) {
      AccountBalanceEvents.notify();
    }
    return result;
  }

  @override
  Future<int?> closeCompany({required int nowMs}) async {
    final db = await _database();
    final refund = await db.transaction((txn) async {
      final company = await _company(txn);
      if (company == null) return null;
      final startedAtMs = company['started_at_ms']! as int;
      if (nowMs < startedAtMs) {
        return -2;
      }
      final completedUnsold = await txn.query(
        'construction_jobs',
        columns: const ['id'],
        where: "status = 'building' AND ends_at_ms <= ?",
        whereArgs: [nowMs],
      );
      if (completedUnsold.isNotEmpty) return -1;
      final refund = ConstructionRules.closureRefundMinor(
        capitalizationMinor: company['capitalization_minor']! as int,
        refundBps: catalog.closureRefundBps,
      );
      if (refund > 0) {
        await _post(
          txn,
          type: 'closure_refund',
          amountMinor: refund,
          direction: 'credit',
          nowMs: nowMs,
        );
      }
      await txn.delete('construction_jobs', where: "status != 'sold'");
      await txn.update('construction_inventory', {'quantity': 0});
      await txn.delete(
        'business_companies',
        where: 'id = ?',
        whereArgs: ['construction'],
      );
      await txn.delete('construction_companies', where: 'id = 1');
      return refund;
    });
    if (refund != null && refund > 0) AccountBalanceEvents.notify();
    return refund;
  }

  Future<Map<String, Object?>?> _company(DatabaseExecutor db) async {
    final rows = await db.query('construction_companies', where: 'id = 1');
    return rows.isEmpty ? null : rows.single;
  }

  Future<Map<String, Object?>> _businessAccount(DatabaseExecutor db) async {
    final rows = await db.query(
      'bank_accounts',
      columns: const ['balance_minor'],
      where: 'id = ?',
      whereArgs: [DatabaseConstants.accountBusiness],
    );
    if (rows.isEmpty) throw StateError('Compte Business absent.');
    return rows.single;
  }

  Future<ConstructionOperationResult> _post(
    DatabaseExecutor db, {
    required String type,
    required int amountMinor,
    required String direction,
    required int nowMs,
    String? resourceId,
    int? quantity,
    int? jobId,
  }) async {
    if (amountMinor <= 0) return ConstructionOperationResult.invalidInput;
    final account = await _businessAccount(db);
    final balance = account['balance_minor']! as int;
    if (direction == 'debit' && balance < amountMinor) {
      return ConstructionOperationResult.insufficientFunds;
    }
    final nextBalanceBig = direction == 'debit'
        ? BigInt.from(balance) - BigInt.from(amountMinor)
        : BigInt.from(balance) + BigInt.from(amountMinor);
    if (!nextBalanceBig.isValidInt) {
      throw StateError('Le solde du Compte Business dépasse la limite SQLite.');
    }
    final nextBalance = nextBalanceBig.toInt();
    final changed = await db.update(
      'bank_accounts',
      {'balance_minor': nextBalance},
      where: 'id = ? AND balance_minor = ?',
      whereArgs: [DatabaseConstants.accountBusiness, balance],
    );
    if (changed != 1) {
      throw StateError(
        'Le solde du Compte Business a changé durant l’opération.',
      );
    }
    await db.insert('construction_ledger', {
      'event_type': type,
      'direction': direction,
      'amount_minor': amountMinor,
      'balance_after_minor': nextBalance,
      'resource_id': resourceId,
      'quantity': quantity,
      'job_id': jobId,
      'created_at_ms': nowMs,
    });
    return ConstructionOperationResult.success;
  }

  static String? _cleanName(String value) {
    final clean = value.trim();
    if (clean.isEmpty || clean.length > 40) return null;
    return clean;
  }

  static int _toInt(BigInt value) {
    if (!value.isValidInt) {
      throw StateError('Valeur financière Construction hors limites.');
    }
    return value.toInt();
  }
}
