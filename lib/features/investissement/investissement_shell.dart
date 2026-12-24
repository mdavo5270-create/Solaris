import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'bourse/bourse_module.dart';
import 'crypto/crypto_module.dart';
import 'immobilier/immobilier_module.dart';

class InvestissementShell extends StatefulWidget {
  const InvestissementShell({
    super.key,
    this.bourseModule,
    this.immobilierModule,
    this.cryptoModule,
    this.active = true,
  });

  final Widget? bourseModule;
  final Widget? immobilierModule;
  final Widget? cryptoModule;
  final bool active;

  @override
  State<InvestissementShell> createState() => _InvestissementShellState();
}

class _InvestissementShellState extends State<InvestissementShell> {
  int _selectedIndex = 0;
  final Set<int> _visited = {0};

  void _select(int index) {
    if (index == _selectedIndex) return;
    setState(() {
      _selectedIndex = index;
      _visited.add(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      _visited.contains(0)
          ? widget.bourseModule ??
                BourseModule(active: widget.active && _selectedIndex == 0)
          : const SizedBox.shrink(),
      _visited.contains(1)
          ? widget.immobilierModule ??
                ImmobilierModule(active: widget.active && _selectedIndex == 1)
          : const SizedBox.shrink(),
      _visited.contains(2)
          ? widget.cryptoModule ??
                CryptoModule(active: widget.active && _selectedIndex == 2)
          : const SizedBox.shrink(),
    ];

    return Column(
      children: [
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
            child: _InvestmentSelector(
              selectedIndex: _selectedIndex,
              onSelected: _select,
            ),
          ),
        ),
        Expanded(
          child: IndexedStack(index: _selectedIndex, children: children),
        ),
      ],
    );
  }
}

class _InvestmentSelector extends StatelessWidget {
  const _InvestmentSelector({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static const _labels = ['Bourse', 'Immobilier', 'Crypto'];
  static const _colors = [AppColors.gold, Color(0xFFADB3BD), Color(0xFFC4E538)];

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: const Color(0xFF1B1C1B),
      borderRadius: BorderRadius.circular(28),
      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
    ),
    child: Row(
      children: [
        for (var index = 0; index < _labels.length; index++)
          Expanded(
            child: Semantics(
              button: true,
              selected: selectedIndex == index,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  color: selectedIndex == index
                      ? _colors[index].withValues(alpha: 0.16)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () => onSelected(index),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOut,
                        style: TextStyle(
                          color: selectedIndex == index
                              ? _colors[index]
                              : const Color(0xFFA9ABA5),
                          fontSize: 14,
                          fontWeight: selectedIndex == index
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                        child: Text(_labels[index]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
