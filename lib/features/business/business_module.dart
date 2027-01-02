import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/engine/account_balance_events.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/mobile_page_frame.dart';
import 'construction/data/construction_repository.dart';
import 'construction/ui/construction_module.dart';
import 'data/business_repository.dart';
import 'bank/bank_screen.dart';
import 'holding/ui/holding_module.dart';
import 'ui/business_controller.dart';
import 'ui/screens/business_found_screen.dart';
import 'ui/screens/business_home_screen.dart';

/// Point d’entrée de l’onglet Business. La navigation est interne pour que la
/// barre principale reste visible.
class BusinessModule extends StatefulWidget {
  const BusinessModule({
    super.key,
    this.controller,
    this.active = true,
    this.constructionStore,
  });

  final BusinessController? controller;
  final bool active;
  final ConstructionStore? constructionStore;

  @override
  State<BusinessModule> createState() => _BusinessModuleState();
}

class _BusinessModuleState extends State<BusinessModule> {
  final GlobalKey<NavigatorState> _navigator = GlobalKey<NavigatorState>();
  late final BusinessController _controller =
      widget.controller ?? BusinessController(store: BusinessRepository());
  Object? _error;
  late final StreamSubscription<void> _accountUpdates;

  @override
  void initState() {
    super.initState();
    _accountUpdates = AccountBalanceEvents.stream.listen((_) {
      unawaited(_refresh());
    });
    _refresh();
  }

  @override
  void didUpdateWidget(covariant BusinessModule oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Le solde a pu changer dans un autre onglet.
    if (widget.active && !oldWidget.active) _refresh();
  }

  Future<void> _refresh() async {
    try {
      await _controller.refresh();
      if (mounted && _error != null) setState(() => _error = null);
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  void dispose() {
    unawaited(_accountUpdates.cancel());
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, child) {
      if (_controller.snapshot != null) return child!;
      return ColoredBox(
        color: AppColors.background,
        child: Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : FilledButton(
                  onPressed: _refresh,
                  child: const Text('Réessayer'),
                ),
        ),
      );
    },
    child: MobilePageFrame(
      // Messages (« Bientôt disponible »…) affichés au-dessus de la barre.
      child: ScaffoldMessenger(
        child: NavigatorPopHandler<Object?>(
          enabled: widget.active,
          onPopWithResult: (_) => _navigator.currentState?.maybePop(),
          child: Navigator(
            key: _navigator,
            onGenerateRoute: (settings) {
              void openConstruction() {
                _navigator.currentState?.push(
                  MaterialPageRoute<void>(
                    builder: (_) => ConstructionModule(
                      store: widget.constructionStore,
                      onChanged: _controller.refresh,
                      onExit: () => _navigator.currentState?.maybePop(),
                    ),
                  ),
                );
              }

              return MaterialPageRoute<void>(
                settings: settings,
                builder: (_) => BusinessHomeScreen(
                  controller: _controller,
                  onOpenConstruction: openConstruction,
                  onOpenBank: openBank,
                  onOpenHolding: openHolding,
                  onOpenFounder: () => _navigator.currentState?.push(
                    MaterialPageRoute<void>(
                      builder: (_) => BusinessFoundScreen(
                        onOpenConstruction: openConstruction,
                        onOpenBank: openBank,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ),
  );

  void openHolding() {
    _navigator.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => HoldingModule(
          openDirectlyIfCreated: true,
          onChanged: _controller.refresh,
          onExit: () => _navigator.currentState?.maybePop(),
        ),
      ),
    );
  }

  void openBank() {
    _navigator.currentState
        ?.push(
          MaterialPageRoute<void>(
            builder: (_) => BankScreen(onChanged: _controller.refresh),
          ),
        )
        .then((_) => _controller.refresh());
  }
}
