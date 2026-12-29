import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/database/daos/account_dao.dart';
import 'package:solaris/core/theme/app_theme.dart';
import 'package:solaris/features/hub/hub_module.dart';

void main() {
  testWidgets(
    'shows checking balance, account number and investment balances',
    (tester) async {
      final accounts = _FakeAccountDao();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: HubModule(accountDao: accounts),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Compte courant'), findsOneWidget);
      expect(find.text('1 234,56 Lira'), findsOneWidget);
      expect(find.text('1234 5678 9012'), findsOneWidget);
      expect(find.text('Compte Titres'), findsOneWidget);
      expect(find.text('200,00 Lira'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(find.text('Compte Immobilier'), findsOneWidget);
      expect(find.text('300,00 Lira'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(find.text('Compte Crypto'), findsOneWidget);
      expect(find.text('400,00 Lira'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(find.text('Compte Business'), findsOneWidget);
      expect(find.text('500,00 Lira'), findsOneWidget);
      expect(find.text('Dépôt'), findsNothing);
      expect(find.text('Retrait'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('refreshes accounts when the inactive Hub becomes active', (
    tester,
  ) async {
    final accounts = _FakeAccountDao();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: HubModule(accountDao: accounts, active: false),
      ),
    );
    await tester.pumpAndSettle();
    expect(accounts.readCount, 1);
    expect(find.text('1 234,56 Lira'), findsOneWidget);

    accounts.checkingBalanceMinor = 654321;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: HubModule(accountDao: accounts, active: true),
      ),
    );
    await tester.pumpAndSettle();

    expect(accounts.readCount, 2);
    expect(find.text('6 543,21 Lira'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _FakeAccountDao extends AccountDao {
  int readCount = 0;
  int checkingBalanceMinor = 123456;

  @override
  Future<List<Map<String, Object?>>> getAccounts() async {
    readCount++;
    return [
      {
        'id': 'acc_checking',
        'balance_minor': checkingBalanceMinor,
        'account_number': '123456789012',
      },
      {'id': 'acc_stocks', 'balance_minor': 20000, 'account_number': '2345'},
      {'id': 'acc_immo', 'balance_minor': 30000, 'account_number': '3456'},
      {'id': 'acc_crypto', 'balance_minor': 40000, 'account_number': '4567'},
      {'id': 'acc_business', 'balance_minor': 50000, 'account_number': '5678'},
    ];
  }
}
