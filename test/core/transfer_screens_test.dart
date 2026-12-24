import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/widgets/transfer_screens.dart';

void main() {
  testWidgets('a rejected transfer shows an insufficient-balance result', (
    tester,
  ) async {
    const colors = TransferScreenColors(
      background: Colors.black,
      surface: Color(0xFF202020),
      accent: Colors.amber,
      muted: Colors.white70,
      error: Colors.red,
      onAccent: Colors.black,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => openTransferScreen(
                context,
                const TransferScreenRequest(
                  direction: TransferDirection.deposit,
                  moduleName: 'Compte Titres',
                  moduleBalanceLabel: 'Solde Compte Titres',
                  checkingBalanceMinor: 10000,
                  moduleBalanceMinor: 500,
                  colors: colors,
                  onTransfer: _rejectTransfer,
                ),
              ),
              child: const Text('Ouvrir'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '50');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Dépôt'));
    await tester.pumpAndSettle();

    expect(find.text('Solde insuffisant'), findsOneWidget);
    expect(find.textContaining('Montant manquant'), findsOneWidget);
    expect(
      find.textContaining('Aucune somme n’a été débitée.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

Future<TransferOutcome> _rejectTransfer(int amountMinor) async =>
    TransferOutcome.failure(
      TransferFailure.insufficientFunds,
      missingMinor: amountMinor,
    );
