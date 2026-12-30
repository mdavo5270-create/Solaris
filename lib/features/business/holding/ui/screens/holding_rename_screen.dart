import 'package:flutter/material.dart';

import '../holding_controller.dart';
import '../../data/holding_models.dart';
import 'holding_widgets.dart';

class HoldingRenameScreen extends StatefulWidget {
  const HoldingRenameScreen({super.key, required this.controller});

  final HoldingController controller;

  @override
  State<HoldingRenameScreen> createState() => _HoldingRenameScreenState();
}

class _HoldingRenameScreenState extends State<HoldingRenameScreen> {
  late final TextEditingController _name = TextEditingController(
    text: widget.controller.snapshot?.name ?? '',
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HoldingPage(
    title: 'Changement de nom',
    roundedHeader: true,
    children: [
      HoldingCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Nom de la holding',
              style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              maxLength: 40,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                hintText: 'Nom de la holding',
                hintStyle: TextStyle(color: HoldingColors.muted),
                enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: Color(0xFF34343E)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: HoldingColors.lightBlue),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Prix : 10 M L · débité du Compte Business',
              style: TextStyle(color: HoldingColors.lightBlue),
            ),
            const SizedBox(height: 14),
            HoldingPrimaryButton(
              label: 'Modifier le nom',
              onPressed: widget.controller.busy ? null : _rename,
            ),
          ],
        ),
      ),
    ],
  );

  Future<void> _rename() async {
    final result = await widget.controller.rename(_name.text);
    if (!mounted) return;
    if (result == HoldingActionResult.success) {
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Nom de la Holding modifié.')),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result == HoldingActionResult.insufficientFunds
              ? 'Solde insuffisant sur le Compte Business.'
              : result == HoldingActionResult.invalidName
              ? 'Saisissez un nom de 1 à 40 caractères.'
              : 'Impossible de modifier le nom.',
        ),
      ),
    );
  }
}
