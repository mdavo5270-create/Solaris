import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/engine/account_balance_events.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/mobile_page_frame.dart';
import 'data/patrimoine_catalog_loader.dart';
import 'data/patrimoine_repository.dart';
import 'ui/patrimoine_controller.dart';
import 'ui/screens/patrimoine_home_screen.dart';

/// Point d’entrée de l’onglet Patrimoine. Sa navigation est interne afin que
/// la barre principale reste visible sur tous les écrans.
class PatrimoineModule extends StatefulWidget {
  const PatrimoineModule({super.key, this.controller, this.active = true});

  final PatrimoineController? controller;
  final bool active;

  @override
  State<PatrimoineModule> createState() => _PatrimoineModuleState();
}

class _PatrimoineModuleState extends State<PatrimoineModule> {
  final GlobalKey<NavigatorState> _navigator = GlobalKey<NavigatorState>();
  PatrimoineController? _controller;
  Object? _error;
  late final StreamSubscription<void> _accountUpdates;

  @override
  void initState() {
    super.initState();
    _accountUpdates = AccountBalanceEvents.stream.listen((_) {
      unawaited(_refresh());
    });
    _load();
  }

  @override
  void didUpdateWidget(covariant PatrimoineModule oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Le solde a pu changer dans un autre onglet.
    if (widget.active && !oldWidget.active) _refresh();
  }

  Future<void> _refresh() async {
    try {
      await _controller?.refresh();
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
    }
  }

  Future<void> _load() async {
    try {
      final controller =
          widget.controller ??
          PatrimoineController(
            catalog: await PatrimoineCatalogLoader().load(),
            store: PatrimoineRepository(),
          );
      await controller.refresh();
      if (!mounted) {
        if (widget.controller == null) controller.dispose();
        return;
      }
      setState(() => _controller = controller);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  void dispose() {
    unawaited(_accountUpdates.cancel());
    if (widget.controller == null) _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return ColoredBox(
        color: AppColors.background,
        child: Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Impossible de charger le patrimoine.'),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () {
                        setState(() => _error = null);
                        _load();
                      },
                      child: const Text('Réessayer'),
                    ),
                  ],
                ),
        ),
      );
    }
    return MobilePageFrame(
      child: NavigatorPopHandler<Object?>(
        enabled: widget.active,
        onPopWithResult: (_) => _navigator.currentState?.maybePop(),
        child: Navigator(
          key: _navigator,
          onGenerateRoute: (settings) => MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => PatrimoineHomeScreen(controller: controller),
          ),
        ),
      ),
    );
  }
}
