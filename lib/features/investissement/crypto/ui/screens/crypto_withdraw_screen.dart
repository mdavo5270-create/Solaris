import 'package:flutter/material.dart';

import '../../application/crypto_controller.dart';
import 'crypto_deposit_screen.dart';
import 'crypto_result_screen.dart';

class CryptoWithdrawScreen extends StatelessWidget {
  const CryptoWithdrawScreen({super.key, required this.controller});

  final CryptoController controller;

  @override
  Widget build(BuildContext context) => CryptoTransferScreen(
    controller: controller,
    operation: CryptoOperation.withdraw,
  );
}
