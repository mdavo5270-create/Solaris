import 'package:flutter/material.dart';
import '../construction_controller.dart';
import '../construction_format.dart';
import '../widgets/construction_widgets.dart';
import '../../data/models/construction_models.dart';

class ConstructionFoundScreen extends StatefulWidget {
  const ConstructionFoundScreen({
    super.key,
    required this.controller,
    required this.onFounded,
    this.onBack,
  });

  final ConstructionController controller;
  final VoidCallback onFounded;
  final VoidCallback? onBack;

  @override
  State<ConstructionFoundScreen> createState() =>
      _ConstructionFoundScreenState();
}

class _ConstructionFoundScreenState extends State<ConstructionFoundScreen> {
  final TextEditingController _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _found() async {
    try {
      final result = await widget.controller.foundCompany(_name.text);
      if (!mounted) return;
      if (result == ConstructionOperationResult.success) {
        widget.onFounded();
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_resultMessage(result))));
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Création impossible : $error')));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) => ConstructionScaffold(
      title: 'Fonde ta société',
      onBack: widget.onBack,
      children: [
        const Text(
          'Choisis un nom, tu pourras bâtir juste après.',
          style: TextStyle(color: ConstructionColors.muted, fontSize: 14),
        ),
        const SizedBox(height: 20),
        const Text(
          'Nom de l’entreprise',
          style: TextStyle(
            color: ConstructionColors.text,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _name,
          maxLength: 40,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            hintText: 'Ex. BERM Construction',
            helperText: 'Laisse vide : un nom sera généré pour toi.',
            filled: true,
            fillColor: ConstructionColors.card,
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        ConstructionPanel(
          child: ConstructionMoneyRow(
            label: 'Coût de création',
            amount: formatConstructionMajor(
              widget.controller.catalog.creationCostLira,
            ),
            emphasized: true,
          ),
        ),
        const SizedBox(height: 22),
        ConstructionPrimaryButton(
          label: 'Fonder une entreprise',
          icon: Icons.add_business_outlined,
          busy: widget.controller.busy,
          onPressed: _found,
        ),
      ],
    ),
  );
}

String _resultMessage(ConstructionOperationResult result) => switch (result) {
  ConstructionOperationResult.insufficientFunds =>
    'Solde Compte Business insuffisant. Effectue un dépôt pour continuer.',
  ConstructionOperationResult.noSlots =>
    'Aucun emplacement Business libre. Achète un emplacement supplémentaire.',
  ConstructionOperationResult.alreadyExists =>
    'Une entreprise Construction existe déjà.',
  ConstructionOperationResult.invalidInput => 'Nom d’entreprise invalide.',
  _ => 'Création impossible.',
};
