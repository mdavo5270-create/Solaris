import '../database/daos/account_dao.dart';
import '../database/database_constants.dart';

enum TransferResult {
  completed,
  unknownAccount,
  insufficientFunds,
  invalidAmount,
}

abstract interface class TransferService {
  Future<TransferResult> send({
    required String recipientAccountNumber,
    required int amountMinor,
  });

  Future<TransferResult> receive({
    required String senderAccountNumber,
    required int amountMinor,
  });
}

class LocalTransferService implements TransferService {
  LocalTransferService({AccountDao? accounts})
    : _accounts = accounts ?? AccountDao();

  final AccountDao _accounts;

  @override
  Future<TransferResult> send({
    required String recipientAccountNumber,
    required int amountMinor,
  }) async {
    if (amountMinor < 100) return TransferResult.invalidAmount;
    final recipientId = await _accounts.findAccountIdByNumber(
      recipientAccountNumber,
    );
    if (recipientId == null) return TransferResult.unknownAccount;
    final senderId = DatabaseConstants.accountChecking;
    final completed = await _accounts.transfer(
      fromAccountId: senderId,
      toAccountId: recipientId,
      amountMinor: amountMinor,
      kind: 'send',
    );
    return completed
        ? TransferResult.completed
        : TransferResult.insufficientFunds;
  }

  @override
  Future<TransferResult> receive({
    required String senderAccountNumber,
    required int amountMinor,
  }) async {
    if (amountMinor < 100) return TransferResult.invalidAmount;
    final senderId = await _accounts.findAccountIdByNumber(senderAccountNumber);
    if (senderId == null) return TransferResult.unknownAccount;
    final completed = await _accounts.transfer(
      fromAccountId: senderId,
      toAccountId: DatabaseConstants.accountChecking,
      amountMinor: amountMinor,
      kind: 'receive',
    );
    return completed
        ? TransferResult.completed
        : TransferResult.insufficientFunds;
  }
}
