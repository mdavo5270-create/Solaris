import 'package:flutter/material.dart';

import '../database/daos/account_dao.dart';
import '../../features/business/business_module.dart';
import '../../features/business/ui/business_controller.dart';
import '../../features/hub/hub_module.dart';
import '../../features/investissement/investissement_shell.dart';
import '../../features/patrimoine/patrimoine_module.dart';
import '../../features/profil/profil_module.dart';
import '../../features/profil/ui/profil_controller.dart';
import '../theme/app_theme.dart';

class SolarisShell extends StatefulWidget {
  const SolarisShell({
    super.key,
    this.hubAccountDao,
    this.businessController,
    this.profilController,
  });

  final AccountDao? hubAccountDao;
  final BusinessController? businessController;
  final ProfilController? profilController;

  @override
  State<SolarisShell> createState() => _SolarisShellState();
}

class _SolarisShellState extends State<SolarisShell> {
  int _selectedIndex = 0;
  final Set<int> _visited = {0};

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      _visited.contains(0)
          ? InvestissementShell(active: _selectedIndex == 0)
          : const SizedBox.shrink(),
      _visited.contains(1)
          ? BusinessModule(
              active: _selectedIndex == 1,
              controller: widget.businessController,
            )
          : const SizedBox.shrink(),
      _visited.contains(2)
          ? HubModule(
              active: _selectedIndex == 2,
              accountDao: widget.hubAccountDao,
            )
          : const SizedBox.shrink(),
      _visited.contains(3)
          ? PatrimoineModule(active: _selectedIndex == 3)
          : const SizedBox.shrink(),
      _visited.contains(4)
          ? ProfilModule(
              active: _selectedIndex == 4,
              controller: widget.profilController,
            )
          : const SizedBox.shrink(),
    ];

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          if (index != _selectedIndex) {
            setState(() {
              _selectedIndex = index;
              _visited.add(index);
            });
          }
        },
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.gold.withValues(alpha: 0.18),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.trending_up_rounded),
            label: 'Investissement',
          ),
          NavigationDestination(
            icon: Icon(Icons.business_center_outlined),
            label: 'Business',
          ),
          NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Hub'),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            label: 'Patrimoine',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
