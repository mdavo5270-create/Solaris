import 'package:sqflite/sqflite.dart';

import '../../../../core/database/app_database.dart';
import '../../../investissement/bourse/catalog/stock_definition.dart';
import '../../../investissement/bourse/catalog/stocks_catalog_loader.dart';
import 'holding_dao.dart';
import 'holding_models.dart';

class HoldingRepository {
  HoldingRepository({
    Future<Database> Function()? databaseProvider,
    Future<List<StockDefinition>> Function()? catalogProvider,
    int Function()? clock,
  }) : _databaseProvider = databaseProvider ?? (() => AppDatabase.instance),
       _catalogProvider = catalogProvider ?? _loadCatalog,
       _clock = clock;

  final Future<Database> Function() _databaseProvider;
  final Future<List<StockDefinition>> Function() _catalogProvider;
  final int Function()? _clock;
  Future<HoldingDao>? _dao;

  static Future<List<StockDefinition>> _loadCatalog() =>
      const StocksCatalogLoader().load();

  Future<HoldingDao> get _store => _dao ??= _createDao();

  Future<HoldingDao> _createDao() async => HoldingDao(
    catalog: await _catalogProvider(),
    databaseProvider: _databaseProvider,
    clock: _clock,
  );

  Future<HoldingSnapshot> read() async => (await _store).read();

  Future<HoldingActionResult> create() async => (await _store).create();

  Future<HoldingActionResult> resume() async => (await _store).resume();

  Future<HoldingActionResult> rename(String name) async =>
      (await _store).rename(name);

  Future<HoldingActionResult> close() async => (await _store).close();
}
