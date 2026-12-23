import 'package:flutter/material.dart';

import '../theme/crypto_theme.dart';
import 'crypto_back_header.dart';

/// Écran plein de confirmation (✓) ou d'échec (!).
class CryptoStatusScreen extends StatelessWidget {
  const CryptoStatusScreen({
    super.key,
    required this.success,
    required this.title,
    required this.message,
    required this.actions,
    this.topGap = 126,
  });

  final bool success;
  final String title;
  final String message;
  final List<Widget> actions;
  final double topGap;

  @override
  Widget build(BuildContext context) => CryptoPage(
    footer: actions,
    children: [
      SizedBox(height: topGap - 14),
      Center(
        child: Container(
          width: 88,
          height: 88,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: success ? CryptoColors.accent : CryptoColors.warning,
            shape: BoxShape.circle,
          ),
          child: Text(
            success ? '✓' : '!',
            style: cryptoText(42, color: CryptoColors.background),
          ),
        ),
      ),
      Text(
        title,
        textAlign: TextAlign.center,
        style: cryptoText(22, weight: FontWeight.w700),
      ),
      Text(
        message,
        textAlign: TextAlign.center,
        style: cryptoText(14, color: CryptoColors.muted, height: 1.6),
      ),
    ],
  );
}
