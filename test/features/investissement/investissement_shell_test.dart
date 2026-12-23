import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/investissement/investissement_shell.dart';

void main() {
  testWidgets('switching investment modules preserves each module state', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InvestissementShell(
            bourseModule: const _StateProbe(label: 'Bourse'),
            immobilierModule: const Text('Bientôt disponible'),
            cryptoModule: const _StateProbe(label: 'Crypto'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Bourse: 0'));
    await tester.pump();
    await tester.tap(find.text('Crypto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crypto: 0'));
    await tester.pump();
    await tester.tap(find.text('Immobilier'));
    await tester.pumpAndSettle();
    expect(find.text('Bientôt disponible'), findsOneWidget);

    await tester.tap(find.text('Crypto'));
    await tester.pumpAndSettle();
    expect(find.text('Crypto: 1'), findsOneWidget);
    await tester.tap(find.text('Bourse'));
    await tester.pumpAndSettle();
    expect(find.text('Bourse: 1'), findsOneWidget);
  });
}

class _StateProbe extends StatefulWidget {
  const _StateProbe({required this.label});

  final String label;

  @override
  State<_StateProbe> createState() => _StateProbeState();
}

class _StateProbeState extends State<_StateProbe> {
  int _count = 0;

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton(
      onPressed: () => setState(() => _count++),
      child: Text('${widget.label}: $_count'),
    ),
  );
}
