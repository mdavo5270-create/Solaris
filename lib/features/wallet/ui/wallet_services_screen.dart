import 'package:flutter/material.dart';

import '../../../core/format/money_format.dart';
import '../../../core/transfers/transfer_service.dart';
import 'wallet_widgets.dart';

class WalletServicesScreen extends StatelessWidget {
  const WalletServicesScreen({
    super.key,
    required this.onBack,
    required this.onOpenCards,
    required this.transferService,
  });

  final VoidCallback onBack;
  final VoidCallback onOpenCards;
  final TransferService transferService;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: walletBackground,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              key: const PageStorageKey('wallet-services'),
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 30),
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Retour',
                      onPressed: onBack,
                      icon: const Icon(Icons.chevron_left_rounded),
                      style: IconButton.styleFrom(
                        backgroundColor: walletSurface,
                        foregroundColor: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Services',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _ServiceTile(
                  icon: Icons.credit_card_rounded,
                  title: 'Mes cartes',
                  subtitle: 'Choisir et changer ma carte',
                  onTap: onOpenCards,
                ),
                const SizedBox(height: 12),
                _ServiceTile(
                  icon: Icons.north_east_rounded,
                  title: 'Envoyer de l’argent',
                  subtitle: 'Transférer depuis mon solde',
                  onTap: () => _showTransfer(context, receiving: false),
                ),
                const SizedBox(height: 12),
                _ServiceTile(
                  icon: Icons.south_west_rounded,
                  title: 'Recevoir de l’argent',
                  subtitle: 'Obtenir un paiement sur mon compte',
                  onTap: () => _showTransfer(context, receiving: true),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showTransfer(
    BuildContext context, {
    required bool receiving,
  }) async {
    final request = await showModalBottomSheet<({String account, int amount})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: walletSurface,
      builder: (_) => _LocalTransferSheet(receiving: receiving),
    );
    if (request == null || !context.mounted) return;
    final result = receiving
        ? await transferService.receive(
            senderAccountNumber: request.account,
            amountMinor: request.amount,
          )
        : await transferService.send(
            recipientAccountNumber: request.account,
            amountMinor: request.amount,
          );
    if (!context.mounted) return;
    final message = switch (result) {
      TransferResult.completed => 'Virement effectué.',
      TransferResult.unknownAccount => 'Ce numéro de compte est inconnu.',
      TransferResult.insufficientFunds =>
        'Le compte source ne dispose pas de fonds suffisants.',
      TransferResult.invalidAmount => 'Montant invalide.',
    };
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _LocalTransferSheet extends StatefulWidget {
  const _LocalTransferSheet({required this.receiving});

  final bool receiving;

  @override
  State<_LocalTransferSheet> createState() => _LocalTransferSheetState();
}

class _LocalTransferSheetState extends State<_LocalTransferSheet> {
  final _accountController = TextEditingController();
  final _amountController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _accountController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _submit() {
    final account = _accountController.text.trim();
    final amount = parseLiraToMinor(_amountController.text);
    if (!RegExp(r'^\d{12}$').hasMatch(account) ||
        amount == null ||
        amount < 100) {
      setState(() => _error = 'Vérifiez le numéro de compte et le montant.');
      return;
    }
    Navigator.pop(context, (account: account, amount: amount));
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.receiving ? 'Recevoir un virement' : 'Envoyer un virement',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _accountController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: widget.receiving
                  ? 'Numéro du compte émetteur'
                  : 'Numéro du compte destinataire',
              errorText: _error,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Montant',
              suffixText: 'Lira',
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _submit,
              child: const Text('Confirmer'),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: walletSurface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: walletLine),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: walletElevated,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: walletGold),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(color: walletMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: walletMuted),
            ],
          ),
        ),
      ),
    );
  }
}
