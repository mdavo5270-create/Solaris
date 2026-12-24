import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/wallet/ui/wallet_services_screen.dart';

void main() {
  testWidgets('deposit and withdrawal service tiles are active and named', (
    tester,
  ) async {
    var deposited = false;
    var withdrawn = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WalletServicesScreen(
            onBack: () {},
            onOpenCards: () {},
            onDeposit: () => deposited = true,
            onWithdraw: () => withdrawn = true,
          ),
        ),
      ),
    );

    expect(find.text('Envoyer de l’argent'), findsNothing);
    expect(find.text('Recevoir de l’argent'), findsNothing);
    expect(find.text('Transférer depuis le solde principal'), findsOneWidget);
    expect(find.text('Transférer vers le solde principal'), findsOneWidget);
    await tester.tap(find.text('Dépôt'));
    expect(deposited, isTrue);
    await tester.tap(find.text('Retrait'));
    expect(withdrawn, isTrue);
  });
}
