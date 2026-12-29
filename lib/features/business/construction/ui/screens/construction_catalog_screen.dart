import 'package:flutter/material.dart';

import '../../data/models/construction_models.dart';
import '../../rules/construction_rules.dart';
import '../construction_controller.dart';
import '../construction_format.dart';
import '../construction_result_message.dart';
import '../widgets/construction_widgets.dart';

class ConstructionCatalogScreen extends StatefulWidget {
  const ConstructionCatalogScreen({super.key, required this.controller});

  final ConstructionController controller;

  @override
  State<ConstructionCatalogScreen> createState() =>
      _ConstructionCatalogScreenState();
}

class _ConstructionCatalogScreenState extends State<ConstructionCatalogScreen> {
  String? _selectedId;

  Future<void> _openSummary(ConstructionBuilding building) async {
    final navigator = Navigator.of(context);
    final launched = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Fermer le récapitulatif',
      barrierColor: Colors.black.withValues(alpha: .72),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (context, animation, secondaryAnimation) =>
          _ConstructionBuildDialog(
            building: building,
            controller: widget.controller,
          ),
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: .94, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );
    if (launched == true && mounted) {
      await navigator.pushNamed('/projects');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final snapshot = widget.controller.snapshot!;
      return ConstructionScaffold(
        title: 'Nouvelle construction',
        children: [
          const Text(
            'Stock de ressources disponible',
            style: TextStyle(color: ConstructionColors.muted),
          ),
          const SizedBox(height: 10),
          ConstructionPanel(
            child: Wrap(
              spacing: 18,
              runSpacing: 10,
              children: [
                for (final resource in ConstructionResource.values)
                  Text(
                    '${resource.label}: ${snapshot.resourceQuantity(resource)} ${resource.unit}',
                    style: const TextStyle(color: ConstructionColors.text),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          for (final building in widget.controller.catalog.buildings) ...[
            _BuildingCard(
              building: building,
              snapshot: snapshot,
              catalog: widget.controller.catalog,
              selected: _selectedId == building.id,
              busy: widget.controller.busy,
              onSelect: () => setState(() => _selectedId = building.id),
              onStart: () => _openSummary(building),
            ),
            const SizedBox(height: 12),
          ],
        ],
      );
    },
  );
}

class _BuildingCard extends StatelessWidget {
  const _BuildingCard({
    required this.building,
    required this.snapshot,
    required this.catalog,
    required this.selected,
    required this.busy,
    required this.onSelect,
    required this.onStart,
  });

  final ConstructionBuilding building;
  final ConstructionSnapshot snapshot;
  final ConstructionCatalog catalog;
  final bool selected;
  final bool busy;
  final VoidCallback onSelect;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final unlocked = ConstructionRules.isUnlocked(
      building: building,
      deliveredJobs: snapshot.deliveredJobs,
      capitalizationMinor: snapshot.capitalizationMinor,
    );
    final missing = _missingResources(building, snapshot);
    return AnimatedContainer(
      key: ValueKey('construction-building-${building.id}'),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: selected
              ? const [Color(0xFFFBE3E8), Color(0xFFFBE3E8)]
              : const [Colors.white, Colors.white],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selected
              ? ConstructionColors.gold
              : ConstructionColors.outline,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onSelect,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.apartment_rounded,
                      color: ConstructionColors.gold,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        building.name,
                        style: const TextStyle(
                          color: ConstructionColors.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    _StatusBadge(
                      label: unlocked ? 'Débloqué' : 'Verrouillé',
                      color: unlocked
                          ? ConstructionColors.green
                          : ConstructionColors.red,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '${building.durationHours} h · Profit ${formatConstructionMajor(building.profitLira)}',
                  style: const TextStyle(color: ConstructionColors.muted),
                ),
                ConstructionMoneyRow(
                  label: 'Vente estimée',
                  amount: formatConstructionMajor(building.salePriceLira),
                ),
                if (!unlocked)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Déblocage : ${building.unlockDelivered} chantiers livrés et capitalisation de ${formatConstructionMajor(building.unlockCapitalizationLira)}.',
                      style: const TextStyle(
                        color: ConstructionColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: selected && unlocked
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (missing.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              const Text(
                                'Pas assez de ressources',
                                style: TextStyle(
                                  color: ConstructionColors.red,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            ConstructionPrimaryButton(
                              label: missing.isEmpty
                                  ? 'Confirmer la construction'
                                  : 'Recharger les ressources',
                              icon: missing.isEmpty
                                  ? Icons.construction_rounded
                                  : Icons.inventory_2_outlined,
                              busy: busy,
                              onPressed: onStart,
                            ),
                          ],
                        )
                      : const SizedBox(width: double.infinity, height: 0),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ConstructionBuildDialog extends StatefulWidget {
  const _ConstructionBuildDialog({
    required this.building,
    required this.controller,
  });

  final ConstructionBuilding building;
  final ConstructionController controller;

  @override
  State<_ConstructionBuildDialog> createState() =>
      _ConstructionBuildDialogState();
}

class _ConstructionBuildDialogState extends State<_ConstructionBuildDialog> {
  bool _busy = false;
  ConstructionOperationResult? _result;
  String? _error;

  Future<void> _build() async {
    if (_busy || _result == ConstructionOperationResult.success) return;
    setState(() {
      _busy = true;
      _result = null;
      _error = null;
    });
    try {
      final snapshot = widget.controller.snapshot!;
      final missing = _missingResources(widget.building, snapshot);
      final amountToDebit = missing.entries.fold<BigInt>(
        BigInt.from(widget.building.siteFeesMinor),
        (total, entry) =>
            total +
            BigInt.from(widget.controller.catalog.unitPriceMinor(entry.key)) *
                BigInt.from(entry.value),
      );
      if (amountToDebit > BigInt.from(snapshot.balanceMinor)) {
        if (mounted) {
          setState(
            () => _result = ConstructionOperationResult.insufficientFunds,
          );
        }
        return;
      }
      if (missing.isNotEmpty) {
        final purchase = await widget.controller.buyResources(missing);
        if (purchase != ConstructionOperationResult.success) {
          if (mounted) setState(() => _result = purchase);
          return;
        }
      }
      final result = await widget.controller.startJob(widget.building.id);
      if (mounted) setState(() => _result = result);
    } catch (error) {
      if (mounted) setState(() => _error = 'Construction impossible : $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? get _resultMessage => switch (_result) {
    null => null,
    ConstructionOperationResult.success => 'Chantier lancé.',
    ConstructionOperationResult.insufficientFunds => 'Solde insuffisant',
    ConstructionOperationResult.insufficientResources =>
      'Pas assez de ressources',
    _ => constructionResultMessage(_result!),
  };

  @override
  Widget build(BuildContext context) {
    final building = widget.building;
    final catalog = widget.controller.catalog;
    final resultMessage = _resultMessage;
    final launched = _result == ConstructionOperationResult.success;
    return SafeArea(
      child: Dialog(
        backgroundColor: ConstructionColors.card,
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: ConstructionColors.outline),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 460,
            maxHeight: MediaQuery.sizeOf(context).height * .86,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    tooltip: 'Fermer',
                    onPressed: _busy
                        ? null
                        : () => Navigator.of(context).pop(false),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: ConstructionColors.muted,
                    ),
                  ),
                ),
                Text(
                  building.name,
                  style: const TextStyle(
                    color: ConstructionColors.text,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                _costRow(
                  '${building.builders} ouvriers',
                  building.builders,
                  ConstructionResource.builders,
                  catalog,
                ),
                _costRow(
                  '${building.metalTons} t de métal',
                  building.metalTons,
                  ConstructionResource.metal,
                  catalog,
                ),
                _costRow(
                  '${building.woodM3} m³ de bois',
                  building.woodM3,
                  ConstructionResource.wood,
                  catalog,
                ),
                _costRow(
                  '${building.concreteM3} m³ de béton',
                  building.concreteM3,
                  ConstructionResource.concrete,
                  catalog,
                ),
                ConstructionMoneyRow(
                  label: 'Finitions et équipements',
                  amount: formatConstructionLira(building.siteFeesMinor),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Sommaire (frais de chantier inclus)',
                  style: TextStyle(
                    color: ConstructionColors.muted,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  formatConstructionMajor(building.totalCostLira),
                  style: const TextStyle(
                    color: ConstructionColors.red,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SizeTransition(
                      sizeFactor: animation,
                      alignment: Alignment.topCenter,
                      child: child,
                    ),
                  ),
                  child: Column(
                    key: ValueKey(
                      resultMessage ?? _error ?? 'construction-form',
                    ),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (resultMessage != null) ...[
                        const SizedBox(height: 14),
                        Text(
                          resultMessage,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: launched
                                ? ConstructionColors.green
                                : ConstructionColors.red,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: ConstructionColors.red),
                        ),
                      ],
                      const SizedBox(height: 14),
                      if (launched)
                        ConstructionPrimaryButton(
                          label: 'Voir en construction',
                          icon: Icons.list_alt_rounded,
                          onPressed: () => Navigator.of(context).pop(true),
                        )
                      else
                        ConstructionPrimaryButton(
                          label: 'Remplir et construire',
                          icon: Icons.construction_rounded,
                          busy: _busy,
                          onPressed: _build,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _costRow(
    String label,
    int quantity,
    ConstructionResource resource,
    ConstructionCatalog catalog,
  ) {
    final amount =
        BigInt.from(quantity) * BigInt.from(catalog.unitPriceMinor(resource));
    if (!amount.isValidInt) {
      throw StateError('Coût des ressources hors limites.');
    }
    return ConstructionMoneyRow(
      label: label,
      amount: formatConstructionLira(amount.toInt()),
    );
  }
}

Map<ConstructionResource, int> _missingResources(
  ConstructionBuilding building,
  ConstructionSnapshot snapshot,
) => {
  for (final resource in ConstructionResource.values)
    if (building.quantityFor(resource) > snapshot.resourceQuantity(resource))
      resource:
          building.quantityFor(resource) - snapshot.resourceQuantity(resource),
};

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: .4)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}
