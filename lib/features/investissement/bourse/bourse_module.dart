import 'package:flutter/material.dart';

import '../../../core/engine/game_ticker.dart';
import 'application/stocks_module_loader.dart';
import 'application/stocks_providers.dart';
import 'ui/screens/bourse_hub_screen.dart';

class BourseModule extends StatefulWidget {
  const BourseModule({super.key, this.providers, this.initialTabIndex = 0});

  final StocksProviders? providers;
  final int initialTabIndex;

  @override
  State<BourseModule> createState() => _BourseModuleState();
}

class _BourseModuleState extends State<BourseModule> {
  StocksProviders? _providers;
  GameTicker? _ticker;
  bool _ownsProviders = false;
  Object? _initializationError;
  String _loadingMessage = 'Chargement du catalogue...';

  @override
  void initState() {
    super.initState();
    final providers = widget.providers;
    if (providers != null) {
      _providers = providers;
      _startTicker(providers);
    } else {
      _initialize();
    }
  }

  @override
  void didUpdateWidget(covariant BourseModule oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.providers != widget.providers && widget.providers != null) {
      _providers = widget.providers;
      _startTicker(widget.providers!);
    }
  }

  Future<void> _initialize() async {
    try {
      if (mounted) {
        setState(() => _loadingMessage = 'Initialisation du marché...');
      }
      final providers = await StocksModuleLoader().load();
      if (mounted) {
        _ownsProviders = true;
        setState(() => _providers = providers);
        _startTicker(providers);
      } else {
        providers.dispose();
      }
    } catch (error) {
      if (mounted) setState(() => _initializationError = error);
    }
  }

  void _startTicker(StocksProviders providers) {
    _ticker?.stop();
    _ticker = GameTicker(
      interval: const Duration(seconds: 50),
      onTick: providers.advanceMarket,
      onError: (error, stackTrace) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'Solaris market ticker',
            context: ErrorDescription(
              'while advancing the offline stock market',
            ),
          ),
        );
      },
    )..start();
  }

  @override
  Widget build(BuildContext context) {
    final providers = _providers;
    final initializationError = _initializationError;
    if (initializationError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Impossible de démarrer la Bourse.\n$initializationError',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    if (providers == null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(_loadingMessage, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }
    return BourseHubScreen(
      providers: providers,
      initialTabIndex: widget.initialTabIndex,
    );
  }

  @override
  void dispose() {
    _ticker?.stop();
    if (_ownsProviders) _providers?.dispose();
    super.dispose();
  }
}
