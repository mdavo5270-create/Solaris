import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/models/construction_models.dart';
import '../../rules/construction_rules.dart';
import '../construction_controller.dart';
import '../construction_format.dart';
import '../construction_result_message.dart';
import '../widgets/construction_widgets.dart';

class ConstructionResourcesScreen extends StatefulWidget {
  const ConstructionResourcesScreen({super.key, required this.controller});

  final ConstructionController controller;

  @override
  State<ConstructionResourcesScreen> createState() =>
      _ConstructionResourcesScreenState();
}

class _ConstructionResourcesScreenState
    extends State<ConstructionResourcesScreen> {
  late final Map<ConstructionResource, TextEditingController> _quantities = {
    for (final resource in ConstructionResource.values)
      resource: TextEditingController(),
  };

  @override
  void dispose() {
    for (final field in _quantities.values) {
      field.dispose();
    }
    super.dispose();
  }

  int _quantity(ConstructionResource resource) =>
      int.tryParse(_quantities[resource]!.text) ?? 0;

  BigInt _estimatedCost() => ConstructionResource.values.fold<BigInt>(
    BigInt.zero,
    (sum, resource) =>
        sum +
        BigInt.from(widget.controller.catalog.unitPriceMinor(resource)) *
            BigInt.from(_quantity(resource)),
  );

  Future<void> _buy() async {
    final quantities = {
      for (final resource in ConstructionResource.values)
        resource: _quantity(resource),
    };
    try {
      final result = await widget.controller.buyResources(quantities);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result == ConstructionOperationResult.success
                ? 'Ressources achetées et ajoutées au stock.'
                : constructionResultMessage(result),
          ),
        ),
      );
      if (result == ConstructionOperationResult.success) {
        for (final field in _quantities.values) {
          field.clear();
        }
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Achat impossible : $error')));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final snapshot = widget.controller.snapshot!;
      return ConstructionScaffold(
        title: 'Ressources',
        children: [
          ConstructionPanel(
            child: ConstructionMoneyRow(
              label: 'Solde Compte Business',
              amount: formatConstructionLira(snapshot.balanceMinor),
              emphasized: true,
            ),
          ),
          const SizedBox(height: 12),
          for (final resource in ConstructionResource.values) ...[
            _ResourceInput(
              resource: resource,
              controller: _quantities[resource]!,
              stock: snapshot.resourceQuantity(resource),
              maxAffordable: ConstructionRules.maxAffordableUnits(
                balanceMinor: snapshot.balanceMinor,
                resource: resource,
                catalog: widget.controller.catalog,
              ),
              unitPriceMinor: widget.controller.catalog.unitPriceMinor(
                resource,
              ),
              onChanged: () => setState(() {}),
            ),
            const SizedBox(height: 10),
          ],
          ConstructionPanel(
            child: ConstructionMoneyRow(
              label: 'Total estimé',
              amount: _estimatedCost().isValidInt
                  ? formatConstructionLira(_estimatedCost().toInt())
                  : 'Montant trop élevé',
              emphasized: true,
            ),
          ),
          const SizedBox(height: 16),
          ConstructionPrimaryButton(
            label: 'Acheter les ressources',
            icon: Icons.shopping_cart_outlined,
            busy: widget.controller.busy,
            onPressed:
                _estimatedCost() == BigInt.zero || !_estimatedCost().isValidInt
                ? null
                : _buy,
          ),
        ],
      );
    },
  );
}

class _ResourceInput extends StatelessWidget {
  const _ResourceInput({
    required this.resource,
    required this.controller,
    required this.stock,
    required this.maxAffordable,
    required this.unitPriceMinor,
    required this.onChanged,
  });

  final ConstructionResource resource;
  final TextEditingController controller;
  final int stock;
  final int maxAffordable;
  final int unitPriceMinor;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => ConstructionPanel(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              constructionResourceIcon(resource),
              color: ConstructionColors.gold,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                resource.label,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              'Stock : $stock ${resource.unit}',
              style: const TextStyle(
                color: ConstructionColors.muted,
                fontSize: 12,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) => onChanged(),
          decoration: InputDecoration(
            labelText: 'Quantité (${resource.unit})',
            filled: true,
            fillColor: ConstructionColors.card,
            suffixText: resource.unit,
            border: const OutlineInputBorder(),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                'Max : $maxAffordable',
                style: const TextStyle(
                  color: ConstructionColors.muted,
                  fontSize: 12,
                ),
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: maxAffordable == 0
                  ? null
                  : () {
                      controller.text = '$maxAffordable';
                      onChanged();
                    },
              child: const Text(
                'Max achetable',
                style: TextStyle(color: ConstructionColors.gold),
              ),
            ),
          ],
        ),
        Text(
          'Prix unitaire : ${formatConstructionLira(unitPriceMinor)}',
          style: const TextStyle(color: ConstructionColors.muted, fontSize: 12),
        ),
      ],
    ),
  );
}
