import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/engine/account_balance_events.dart';
import 'application/crypto_controller.dart';
import 'application/crypto_service.dart';
import 'catalog/crypto_catalog_loader.dart';
import 'data/crypto_repository_impl.dart';
import 'ui/screens/crypto_home_screen.dart';
import 'ui/theme/crypto_theme.dart';

/// Point d'entrée autonome (onglet Investissement → Crypto) :
/// `Navigator.push(context, MaterialPageRoute(builder: (_) => const CryptoModule()))`
class CryptoModule extends StatefulWidget {
  const CryptoModule({super.key, this.controller, this.active = true});

  static const routeName = '/investissement/crypto';

  /// Injecté par les tests ; sinon créé sur la base de l'application.
  final CryptoController? controller;
  final bool active;

  @override
  State<CryptoModule> createState() => _CryptoModuleState();
}

class _CryptoModuleState extends State<CryptoModule> {
  CryptoController? _controller;
  Object? _error;
  late final StreamSubscription<void> _accountUpdates;

  @override
  void initState() {
    super.initState();
    _accountUpdates = AccountBalanceEvents.stream.listen((_) {
      final controller = _controller;
      if (controller != null) unawaited(_refreshAfterAccountChange(controller));
    });
    _load();
  }

  @override
  void didUpdateWidget(covariant CryptoModule oldWidget) {
    super.didUpdateWidget(oldWidget);
    final controller = _controller;
    if (controller != null) {
      controller.setActive(widget.active);
    }
    if (!oldWidget.active && widget.active) {
      if (controller != null) _refreshOnActivate(controller);
    }
  }

  Future<void> _refreshOnActivate(CryptoController controller) async {
    await controller.refresh();
  }

  Future<void> _refreshAfterAccountChange(CryptoController controller) async {
    await controller.refresh(publishMarketUpdate: false);
  }

  Future<void> _load() async {
    try {
      var controller = widget.controller;
      controller ??= CryptoController(
        CryptoService(
          catalog: await const CryptoCatalogLoader().load(),
          repository: CryptoRepositoryImpl(),
        ),
      );
      await controller.start(active: widget.active);
      if (!mounted) {
        if (widget.controller == null) controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _error = controller!.error;
      });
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
    final outer = Navigator.maybeOf(context);
    final Widget child;
    if (_error != null) {
      child = Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Text(
            'Impossible de démarrer le module Crypto.\n$_error',
            textAlign: TextAlign.center,
          ),
        ),
      );
    } else if (controller == null) {
      child = const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Initialisation du marché Crypto…'),
            ],
          ),
        ),
      );
    } else {
      child = CryptoHomeScreen(
        controller: controller,
        onExit: outer != null && outer.canPop() ? () => outer.pop() : null,
      );
    }
    return Theme(data: cryptoTheme(), child: child);
  }
}
