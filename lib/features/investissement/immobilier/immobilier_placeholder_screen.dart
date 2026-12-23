import 'package:flutter/material.dart';

class ImmobilierPlaceholderScreen extends StatelessWidget {
  const ImmobilierPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
    backgroundColor: Color(0xFF111111),
    body: Center(
      child: Text(
        'Bientôt disponible',
        style: TextStyle(color: Colors.white70, fontSize: 16),
      ),
    ),
  );
}
