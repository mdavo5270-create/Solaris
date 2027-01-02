import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart' as ffi_web;

import 'database_constants.dart';
import 'migrations/database_migration_v1.dart';
import 'migrations/database_migration_v10.dart';
import 'migrations/database_migration_v11.dart';
import 'migrations/database_migration_v12.dart';
import 'migrations/database_migration_v13.dart';
import 'migrations/database_migration_v14.dart';
import 'migrations/database_migration_v15.dart';
import 'migrations/database_migration_v16.dart';
import 'migrations/database_migration_v17.dart';
import 'migrations/database_migration_v2.dart';
import 'migrations/database_migration_v3.dart';
import 'migrations/database_migration_v4.dart';
import 'migrations/database_migration_v5.dart';
import 'migrations/database_migration_v6.dart';
import 'migrations/database_migration_v7.dart';
import 'migrations/database_migration_v8.dart';
import 'migrations/database_migration_v9.dart';
import 'seeds/initial_data.dart';

class AppDatabase {
  AppDatabase._();

  static Future<Database>? _opening;

  static Future<Database> get instance => _opening ??= _open();

  static Future<Database> _open() async {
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
    final db = await openDatabase(
      path,
      version: DatabaseConstants.dbVersion,
      onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        await _runMigration(db, DatabaseMigrationV1.statements);
        await _runMigration(db, DatabaseMigrationV2.statements);
        await _runMigration(db, DatabaseMigrationV3.statements);
        await _runMigration(db, DatabaseMigrationV4.statements);
        await _runMigration(db, DatabaseMigrationV5.statements);
        await _runMigration(db, DatabaseMigrationV6.statements);
        await _runMigration(db, DatabaseMigrationV7.statements);
        await _runMigration(db, DatabaseMigrationV8.statements);
        await _runMigration(db, DatabaseMigrationV9.statements);
        await _runMigration(db, DatabaseMigrationV10.statements);
        await _runMigration(db, DatabaseMigrationV11.statements);
        await _runMigration(db, DatabaseMigrationV12.statements);
        await _runMigration(db, DatabaseMigrationV13.statements);
        await _runMigration(db, DatabaseMigrationV14.statements);
        await _runMigration(db, DatabaseMigrationV15.statements);
        await _runMigration(db, DatabaseMigrationV16.statements);
        await _runMigration(db, DatabaseMigrationV17.statements);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 1) {
          await _runMigration(db, DatabaseMigrationV1.statements);
        }
        if (oldVersion < 2) {
          await _runMigration(db, DatabaseMigrationV2.statements);
        }
        if (oldVersion < 3) {
          await _runMigration(db, DatabaseMigrationV3.statements);
        }
        if (oldVersion < 4) {
          await _runMigration(db, DatabaseMigrationV4.statements);
        }
        if (oldVersion < 5) {
          await _runMigration(db, DatabaseMigrationV5.statements);
        }
        if (oldVersion < 6) {
          await _runMigration(db, DatabaseMigrationV6.statements);
        }
        if (oldVersion < 7) {
          await _runMigration(db, DatabaseMigrationV7.statements);
        }
        if (oldVersion < 8) {
          await _runMigration(db, DatabaseMigrationV8.statements);
        }
        if (oldVersion < 9) {
          await _runMigration(db, DatabaseMigrationV9.statements);
        }
        if (oldVersion < 10) {
          await _runMigration(db, DatabaseMigrationV10.statements);
        }
        if (oldVersion < 11) {
          await _runMigration(db, DatabaseMigrationV11.statements);
        }
        if (oldVersion < 12) {
          await _runMigration(db, DatabaseMigrationV12.statements);
        }
        if (oldVersion < 13) {
          await _runMigration(db, DatabaseMigrationV13.statements);
        }
        if (oldVersion < 14) {
          await _runMigration(db, DatabaseMigrationV14.statements);
        }
        if (oldVersion < 15) {
          await _runMigration(db, DatabaseMigrationV15.statements);
        }
        if (oldVersion < 16) {
          await _runMigration(db, DatabaseMigrationV16.statements);
        }
        if (oldVersion < 17) {
          await _runMigration(db, DatabaseMigrationV17.statements);
        }
      },
    );
    await InitialData.seedIfNeeded(db);
    return db;
  }

  static Future<void> _runMigration(
    DatabaseExecutor db,
    List<String> statements,
  ) async {
    for (final statement in statements) {
      await db.execute(statement);
    }
  }
}
