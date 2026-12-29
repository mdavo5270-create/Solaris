import 'package:flutter/material.dart';

import '../data/construction_catalog_loader.dart';
import '../data/models/construction_models.dart';
import '../data/construction_repository.dart';
import 'construction_controller.dart';
import 'screens/construction_dashboard_screen.dart';
import 'screens/construction_finances_screen.dart';
import 'screens/construction_found_screen.dart';
import 'screens/construction_projects_screen.dart';
import 'screens/construction_rename_screen.dart';
import 'screens/construction_resources_screen.dart';
import 'screens/construction_sales_screen.dart';
import 'screens/construction_catalog_screen.dart';

class ConstructionModule extends StatefulWidget {
  const ConstructionModule({
    super.key,
    this.store,
    this.catalog,
    this.onChanged,
    this.onExit,
  });

  final ConstructionStore? store;
  final ConstructionCatalog? catalog;
  final Future<void> Function()? onChanged;
  final VoidCallback? onExit;

  @override
  State<ConstructionModule> createState() => _ConstructionModuleState();
}

class _ConstructionModuleState extends State<ConstructionModule> {
  final GlobalKey<NavigatorState> _navigator = GlobalKey<NavigatorState>();
  ConstructionController? _controller;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final catalog =
          widget.catalog ?? await const ConstructionCatalogLoader().load();
      final controller = ConstructionController(
        store: widget.store ?? ConstructionRepository(catalog: catalog),
        catalog: catalog,
        onChanged: widget.onChanged,
      );
      await controller.refresh();
      if (!mounted) {
        controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _loading = false;
        _error = null;
      });
    } catch (error, stack) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error;
      });
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
    }
  }

  void _replaceRoot(String route) {
    _navigator.currentState?.pushNamedAndRemoveUntil(route, (_) => false);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_loading || controller == null) {
      return Scaffold(
        backgroundColor: const Color(0xFF07080A),
        body: Center(
          child: _error == null
              ? const CircularProgressIndicator(color: Color(0xFFFFC533))
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Impossible de charger Construction.'),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () {
                        setState(() {
                          _loading = true;
                          _error = null;
                        });
                        _load();
                      },
                      child: const Text('Réessayer'),
                    ),
                  ],
                ),
        ),
      );
    }
    return NavigatorPopHandler<Object?>(
      onPopWithResult: (_) {
        final navigator = _navigator.currentState;
        if (navigator?.canPop() ?? false) {
          navigator!.pop();
        } else {
          widget.onExit?.call();
        }
      },
      child: Navigator(
        key: _navigator,
        onGenerateRoute: (settings) {
          return PageRouteBuilder<void>(
            settings: settings,
            transitionDuration: const Duration(milliseconds: 260),
            reverseTransitionDuration: const Duration(milliseconds: 220),
            pageBuilder: (context, animation, secondaryAnimation) =>
                ListenableBuilder(
                  listenable: controller,
                  builder: (context, _) {
                    final snapshot = controller.snapshot;
                    if (snapshot == null) {
                      return const Scaffold(
                        backgroundColor: Color(0xFF07080A),
                        body: Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFFFFC533),
                          ),
                        ),
                      );
                    }
                    switch (settings.name) {
                      case '/projects':
                        return ConstructionProjectsScreen(
                          controller: controller,
                        );
                      case '/sales':
                        return ConstructionSalesScreen(controller: controller);
                      case '/resources':
                        return ConstructionResourcesScreen(
                          controller: controller,
                        );
                      case '/catalog':
                        return ConstructionCatalogScreen(
                          controller: controller,
                        );
                      case '/finances':
                        return ConstructionFinancesScreen(
                          controller: controller,
                          onRenamed: () => _replaceRoot('/dashboard'),
                          onClosed: () => _replaceRoot('/found'),
                        );
                      case '/rename':
                        return ConstructionRenameScreen(
                          controller: controller,
                          onRenamed: () => _navigator.currentState?.pop(true),
                        );
                      case '/dashboard':
                        return ConstructionDashboardScreen(
                          controller: controller,
                          onExit: widget.onExit,
                          onProjects: () =>
                              _navigator.currentState?.pushNamed('/projects'),
                          onSales: () =>
                              _navigator.currentState?.pushNamed('/sales'),
                          onResources: () =>
                              _navigator.currentState?.pushNamed('/resources'),
                          onCatalog: () =>
                              _navigator.currentState?.pushNamed('/catalog'),
                          onFinances: () =>
                              _navigator.currentState?.pushNamed('/finances'),
                        );
                      case '/found':
                      default:
                        if (snapshot.hasCompany) {
                          return ConstructionDashboardScreen(
                            controller: controller,
                            onExit: widget.onExit,
                            onProjects: () =>
                                _navigator.currentState?.pushNamed('/projects'),
                            onSales: () =>
                                _navigator.currentState?.pushNamed('/sales'),
                            onResources: () => _navigator.currentState
                                ?.pushNamed('/resources'),
                            onCatalog: () =>
                                _navigator.currentState?.pushNamed('/catalog'),
                            onFinances: () =>
                                _navigator.currentState?.pushNamed('/finances'),
                          );
                        }
                        return ConstructionFoundScreen(
                          controller: controller,
                          onFounded: () => _replaceRoot('/dashboard'),
                          onBack: widget.onExit,
                        );
                    }
                  },
                ),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  final curved = CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                    reverseCurve: Curves.easeInCubic,
                  );
                  return FadeTransition(
                    opacity: curved,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.035, 0),
                        end: Offset.zero,
                      ).animate(curved),
                      child: child,
                    ),
                  );
                },
          );
        },
      ),
    );
  }
}
