import 'package:flutter/material.dart';

import 'application/crypto_controller.dart';
import 'application/crypto_service.dart';
import 'catalog/crypto_catalog_loader.dart';
import 'data/crypto_repository_impl.dart';
import 'ui/screens/crypto_home_screen.dart';
import 'ui/theme/crypto_theme.dart';

/// Point d'entrée autonome (onglet Investissement → Crypto) :
/// `Navigator.push(context, MaterialPageRoute(builder: (_) => const CryptoModule()))`
class CryptoModule extends StatefulWidget {
  const CryptoModule({super.key, this.controller});

  static const routeName = '/investissement/crypto';

  /// Injecté par les tests ; sinon créé sur la base de l'application.
  final CryptoController? controller;

  @override
  State<CryptoModule> createState() => _CryptoModuleState();
}

class _CryptoModuleState extends State<CryptoModule> {
  final _navigator = GlobalKey<NavigatorState>();
  CryptoController? _controller;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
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
      await controller.start();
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
      child = const Scaffold(body: Center(child: CircularProgressIndicator()));
    } else {
      // Navigation interne : « Retour à l'accueil » reste dans le module.
      child = NavigatorPopHandler(
        onPopWithResult: (_) => _navigator.currentState?.maybePop(),
        child: Navigator(
          key: _navigator,
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (_) => CryptoHomeScreen(
              controller: controller,
              onExit: outer != null && outer.canPop()
                  ? () => outer.pop()
                  : null,
            ),
          ),
        ),
      );
    }
    return Theme(data: cryptoTheme(), child: child);
  }
}
