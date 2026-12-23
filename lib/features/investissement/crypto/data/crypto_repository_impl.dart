import 'package:sqflite/sqflite.dart';

import '../../../../core/database/app_database.dart';
import '../contracts/crypto_repository.dart';
import 'crypto_dao.dart';

class CryptoRepositoryImpl implements CryptoRepository {
  CryptoRepositoryImpl({Future<Database> Function()? database})
    : _database = database ?? (() => AppDatabase.instance);

  final Future<Database> Function() _database;

  @override
  Future<CryptoDao> read() async => CryptoDao(await _database());

  @override
  Future<T> transaction<T>(Future<T> Function(CryptoDao dao) action) async =>
      (await _database()).transaction((txn) => action(CryptoDao(txn)));
}
