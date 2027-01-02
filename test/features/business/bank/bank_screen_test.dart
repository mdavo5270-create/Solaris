import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/business/bank/bank_repository.dart';
import 'package:solaris/features/business/bank/bank_screen.dart';

class _BankRepository extends BankRepository {
  _BankRepository(this.state);

  final Map<String, Object?> state;
  int closeCalls = 0;

  @override
  Future<Map<String, Object?>?> advance() async => state;

  @override
  Future<int> closeRefundPreview() async => 10000;

  @override
  Future<int> close() async {
    closeCalls++;
    return 10000;
  }

  @override
  Future<String?> expand() async => null;
}

void main() {
  testWidgets('la clôture de la Banque exige une confirmation visible', (
    tester,
  ) async {
    final repository = _BankRepository({
      'status': 'active',
      'level': 1,
      'equity_minor': 100000,
      'deposits_minor': 0,
      'invested_minor': 200000,
      'total_paid_minor': 0,
      'last_tax_minor': 0,
      'last_net_minor': 0,
      'last_new_deposits_minor': 0,
      'last_credit_minor': 0,
      'last_interest_minor': 0,
      'upgrade_end_ms': 0,
      'balance_minor': 500000,
      'name': 'Banque test',
    });
    await tester.pumpWidget(
      MaterialApp(home: BankScreen(repository: repository)),
    );
    await tester.pump();
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fermer l’entreprise'));
    await tester.pumpAndSettle();

    expect(find.text('Fermer la Banque ?'), findsOneWidget);
    expect(find.textContaining('100,00 L'), findsOneWidget);
    expect(find.textContaining('aucun bonus'), findsOneWidget);

    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(repository.closeCalls, 0);
  });
}
