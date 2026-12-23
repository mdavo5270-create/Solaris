import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/wallet/ui/wallet_services_screen.dart';

void main() {
  testWidgets('sending and receiving are unavailable without opening a form', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WalletServicesScreen(onBack: () {}, onOpenCards: () {}),
        ),
      ),
    );

    expect(find.text('Bientôt disponible'), findsNWidgets(2));
    await tester.tap(find.text('Envoyer de l’argent'));
    await tester.pumpAndSettle();
    expect(find.text('Confirmer'), findsNothing);
    expect(find.text('Recevoir de l’argent'), findsOneWidget);
  });
}
