import 'package:flutter/material.dart';

import '../../data/models/construction_models.dart';
import '../construction_controller.dart';
import '../construction_format.dart';
import '../construction_result_message.dart';
import '../widgets/construction_widgets.dart';

class ConstructionRenameScreen extends StatefulWidget {
  const ConstructionRenameScreen({
    super.key,
    required this.controller,
    required this.onRenamed,
  });

  final ConstructionController controller;
  final VoidCallback onRenamed;

  @override
  State<ConstructionRenameScreen> createState() =>
      _ConstructionRenameScreenState();
}

class _ConstructionRenameScreenState extends State<ConstructionRenameScreen> {
  final TextEditingController _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _rename() async {
    try {
      final result = await widget.controller.renameCompany(_name.text);
      if (!mounted) return;
      if (result == ConstructionOperationResult.success) {
        widget.onRenamed();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(constructionResultMessage(result))),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Renommage impossible : $error')));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) => ConstructionScaffold(
      title: 'Changement de nom',
      children: [
        const Text(
          'Saisis le nouveau nom de ta société de construction.',
          style: TextStyle(color: ConstructionColors.muted),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _name,
          maxLength: 40,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Nouveau nom',
            filled: true,
            fillColor: ConstructionColors.card,
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 14),
        ConstructionPanel(
          child: ConstructionMoneyRow(
            label: 'Frais de renommage',
            amount: formatConstructionMajor(
              widget.controller.catalog.renameCostLira,
            ),
            emphasized: true,
          ),
        ),
        const SizedBox(height: 20),
        ConstructionPrimaryButton(
          label: 'Confirmer le nouveau nom',
          icon: Icons.check_rounded,
          busy: widget.controller.busy,
          onPressed: _rename,
        ),
      ],
    ),
  );
}
