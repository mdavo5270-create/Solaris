import '../data/crypto_dao.dart';

abstract interface class CryptoRepository {
  /// Lectures hors transaction.
  Future<CryptoDao> read();

  /// Exécute [action] de façon atomique.
  Future<T> transaction<T>(Future<T> Function(CryptoDao dao) action);
}
