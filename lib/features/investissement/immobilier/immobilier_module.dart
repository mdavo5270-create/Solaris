import 'package:flutter/material.dart';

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

  @override
  void initState() {
    super.initState();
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
    if (widget.active && !oldWidget.active) _controller?.refresh();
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
