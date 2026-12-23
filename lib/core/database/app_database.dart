import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart' as ffi_web;

import '../../features/investissement/crypto/data/crypto_dao.dart';
import 'database_constants.dart';

class AppDatabase {
  AppDatabase._();

  static Database? _database;

  static Future<Database> get instance async {
    if (_database != null) return _database!;
    late final String path;
    if (kIsWeb) {
      databaseFactory = ffi_web.databaseFactoryFfiWeb;
      path = 'solaris.db';
    } else {
      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        ffi.sqfliteFfiInit();
        databaseFactory = ffi.databaseFactoryFfi;
      }
      final directory = await getApplicationDocumentsDirectory();
      path = p.join(directory.path, 'solaris', 'solaris.db');
      await Directory(p.dirname(path)).create(recursive: true);
    }
    _database = await openDatabase(
      path,
      version: DatabaseConstants.dbVersion,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE bank_accounts (id TEXT PRIMARY KEY, balance_minor INTEGER NOT NULL)',
        );
        await db.insert('bank_accounts', {
          'id': DatabaseConstants.accountChecking,
          'balance_minor': 100000000,
        });
        await db.insert('bank_accounts', {
          'id': DatabaseConstants.accountStocks,
          'balance_minor': 0,
        });
        await db.execute(
          'CREATE TABLE stock_ledger (id INTEGER PRIMARY KEY AUTOINCREMENT, ticker TEXT NOT NULL, quantity INTEGER NOT NULL, price_minor INTEGER NOT NULL, fees_minor INTEGER NOT NULL, side TEXT NOT NULL, created_at INTEGER NOT NULL)',
        );
        await db.execute(
          'CREATE TABLE stock_dividend_ledger (id INTEGER PRIMARY KEY AUTOINCREMENT, ticker TEXT NOT NULL, amount_minor INTEGER NOT NULL, created_at INTEGER NOT NULL)',
        );
        await db.execute(
          'CREATE TABLE stock_positions (ticker TEXT PRIMARY KEY, quantity INTEGER NOT NULL, average_cost_minor INTEGER NOT NULL)',
        );
        await db.execute(
          'CREATE TABLE market_state (ticker TEXT PRIMARY KEY, price_minor INTEGER NOT NULL, tick INTEGER NOT NULL, seed INTEGER NOT NULL, updated_at INTEGER NOT NULL)',
        );
        await db.execute(
          'CREATE TABLE candles (ticker TEXT NOT NULL, tick INTEGER NOT NULL, open_minor INTEGER NOT NULL, high_minor INTEGER NOT NULL, low_minor INTEGER NOT NULL, close_minor INTEGER NOT NULL, volume INTEGER NOT NULL, PRIMARY KEY (ticker, tick))',
        );
        await db.execute(
          'CREATE INDEX idx_stock_ledger_created_at ON stock_ledger(created_at)',
        );
        await CryptoSchema.migrate(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await CryptoSchema.migrate(db);
      },
    );
    return _database!;
  }
}