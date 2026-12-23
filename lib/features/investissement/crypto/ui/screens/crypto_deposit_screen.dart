import 'package:flutter/material.dart';

import '../../application/crypto_controller.dart';
import '../theme/crypto_theme.dart';
import '../widgets/crypto_back_header.dart';
import 'crypto_result_screen.dart';

/// Formulaire commun au dépôt et au retrait.
class CryptoTransferScreen extends StatefulWidget {
  const CryptoTransferScreen({
    super.key,
    required this.controller,
    required this.operation,
  });

  final CryptoController controller;
  final CryptoOperation operation;

  @override
  State<CryptoTransferScreen> createState() => _CryptoTransferScreenState();
}

class _CryptoTransferScreenState extends State<CryptoTransferScreen> {
  final _input = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _submit(int amount) async {
    setState(() => _busy = true);
    final api = widget.controller.api;
    final result = await widget.controller.run(
      () => widget.operation == CryptoOperation.deposit
          ? api.deposit(amount)
          : api.withdraw(amount),
    );
    if (mounted) {
      showCryptoResult(context, widget.controller, result, widget.operation);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final deposit = widget.operation == CryptoOperation.deposit;
      final data = widget.controller.snapshot!;
      final amount = parseDecimal(_input.text, 2) ?? 0;
      final source = deposit ? data.checkingMinor : data.cryptoMinor;
      return CryptoPage(
        footer: [
          CryptoButton(
            deposit ? 'Déposer' : 'Retirer',
            onTap: amount > 0 && !_busy ? () => _submit(amount) : null,
          ),
        ],
        children: [
          CryptoBackHeader(title: deposit ? 'Dépôt' : 'Retrait'),
          CryptoAmountField(
            label: deposit ? 'Montant à déposer' : 'Montant à retirer',
            suffix: 'Lira',
            controller: _input,
            onChanged: (_) => setState(() {}),
          ),
          CryptoInfoPanel({
            if (deposit) ...{
              'Solde Compte Courant': lira(data.checkingMinor),
              'Solde Crypto': lira(data.cryptoMinor),
            } else
              'Solde disponible': lira(data.cryptoMinor),
            'Frais': lira(0),
          }),
          if (amount > source)
            Text(
              'Solde insuffisant',
              style: cryptoText(13, color: const Color(0xFFFF8A80)),
            ),
        ],
      );
    },
  );
}

class CryptoDepositScreen extends StatelessWidget {
  const CryptoDepositScreen({super.key, required this.controller});

  final CryptoController controller;

  @override
  Widget build(BuildContext context) => CryptoTransferScreen(
    controller: controller,
    operation: CryptoOperation.deposit,
  );
}
