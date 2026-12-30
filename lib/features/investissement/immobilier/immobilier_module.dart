import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/engine/account_balance_events.dart';
import '../../../core/engine/game_ticker.dart';
import '../../../core/widgets/mobile_page_frame.dart';
import 'application/immobilier_controller.dart';
import 'application/immobilier_loader.dart';
import 'ui/immo_theme.dart';
import 'ui/screens/immo_home_screen.dart';

class ImmobilierModule extends StatefulWidget {
  const ImmobilierModule({super.key, this.controller, this.active = true});

  final ImmobilierController? controller;

  /// Vrai quand l’onglet Immobilier est affiché : le solde est alors rafraîchi.
  final bool active;

  @override
  State<ImmobilierModule> createState() => _ImmobilierModuleState();
}

class _ImmobilierModuleState extends State<ImmobilierModule> {
  ImmobilierController? _controller;
  GameTicker? _ticker;
  Object? _error;
  late final StreamSubscription<void> _accountUpdates;

  @override
  void initState() {
    super.initState();
    _accountUpdates = AccountBalanceEvents.stream.listen((_) {
      final controller = _controller;
      if (controller != null) unawaited(_refreshOnActivate(controller));
    });
    final controller = widget.controller;
    if (controller != null) {
      _start(controller);
    } else {
      _load();
    }
  }

  @override
  void didUpdateWidget(covariant ImmobilierModule oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active == widget.active) return;
    if (widget.active) {
      final controller = _controller;
      if (controller != null) {
        _refreshOnActivate(controller);
        _startTicker(controller);
      }
    } else {
      _ticker?.stop();
    }
  }

  Future<void> _refreshOnActivate(ImmobilierController controller) async {
    try {
      await controller.refresh();
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'Solaris property balance refresh',
          context: ErrorDescription(
            'while refreshing the account after returning to Immobilier',
          ),
        ),
      );
    }
  }

  Future<void> _load() async {
    try {
      final controller = await ImmobilierLoader().load();
      if (!mounted) {
        controller.dispose();
        return;
      }
      setState(() => _start(controller));
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  /// Versement automatique des loyers tant que le module est ouvert.
  void _start(ImmobilierController controller) {
    _controller = controller;
    if (!widget.active) return;
    _startTicker(controller);
  }

  void _startTicker(ImmobilierController controller) {
    _ticker?.stop();
    _ticker = GameTicker(
      interval: const Duration(seconds: 50),
      onTick: controller.refresh,
      onError: (error, stack) => FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      ),
    )..start();
  }

  @override
  void dispose() {
    unawaited(_accountUpdates.cancel());
    _ticker?.stop();
    if (widget.controller == null) _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return MobilePageFrame(
      child: Scaffold(
        backgroundColor: ImmoColors.background,
        body: _error != null
            ? Center(child: Text('Immobilier indisponible.\n$_error'))
            : controller == null
            ? const Center(child: CircularProgressIndicator())
            : ImmoHomeScreen(controller: controller),
      ),
    );
  }
}
