import 'package:flutter/material.dart';

import '../../../../../core/widgets/mobile_page_frame.dart';
import '../immo_theme.dart';

/// Écran 7 : envoyer de l’argent.
class SendMoneyScreen extends StatelessWidget {
  const SendMoneyScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const _UnderConstruction('Envoyer de l’argent');
}

/// Écran 8 : recevoir de l’argent.
class ReceiveMoneyScreen extends StatelessWidget {
  const ReceiveMoneyScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const _UnderConstruction('Recevoir de l’argent');
}

class _UnderConstruction extends StatelessWidget {
  const _UnderConstruction(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => MobilePageFrame(
    child: Scaffold(
      backgroundColor: ImmoColors.background,
      appBar: AppBar(centerTitle: false, title: Text(title)),
      body: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.construction_rounded, size: 56, color: ImmoColors.gold),
            SizedBox(height: 16),
            Text(
              'En cours de construction',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    ),
  );
}
