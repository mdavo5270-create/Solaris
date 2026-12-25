import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/engine/game_ticker.dart';
import '../../wallet/state/wallet_controller.dart';
import 'rules/pricing/stock_market_config.dart';
import 'application/stocks_module_loader.dart';
import 'application/stocks_providers.dart';
import 'ui/screens/bourse_hub_screen.dart';

class BourseModule extends StatefulWidget {
  const BourseModule({
    super.key,
    this.providers,
    this.walletController,
    this.initialTabIndex = 0,
    this.active = true,
  });

  final StocksProviders? providers;
  final WalletController? walletController;
  final int initialTabIndex;
  final bool active;

  @override
  State<BourseModule> createState() => _BourseModuleState();
}

class _BourseModuleState extends State<BourseModule> {
  StocksProviders? _providers;
  WalletController? _walletController;
  GameTicker? _ticker;
  bool _ownsProviders = false;
  bool _ownsWalletController = false;
  Object? _initializationError;
  String _loadingMessage = 'Chargement du catalogue...';

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  @override
  void didUpdateWidget(covariant BourseModule oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active && _providers != null) {
      if (widget.active) {
        _refreshAccountsOnActivate(_providers!, _walletController!);
        // Pas de ticker tant que le rattrapage n'est pas terminé.
        if (!_providers!.isCatchingUp) _startTicker(_providers!);
      } else {
        _ticker?.stop();
      }
    }
  }

  Future<void> _refreshAccountsOnActivate(
    StocksProviders providers,
    WalletController walletController,
  ) async {
    // La fin du rattrapage rafraîchira elle-même les comptes.
    if (providers.isCatchingUp) return;
    try {
      await providers.refresh();
      if (!walletController.initialized) {
        await walletController.initialize(
          portfolioMarketValueMinor: providers.portfolioMarketValueMinor,
        );
      } else {
        await walletController.updateFortune(
          checkingCashMinor: providers.checkingCashMinor,
          stocksCashMinor: providers.stocksCashMinor,
          portfolioMarketValueMinor: providers.portfolioMarketValueMinor,
        );
      }
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'Solaris investment balance refresh',
          context: ErrorDescription(
            'while refreshing the account after returning to Bourse',
          ),
        ),
      );
    }
  }

  Future<void> _initialize() async {
    StocksProviders? providers;
    WalletController? walletController;
    try {
      if (mounted) {
        setState(() => _loadingMessage = 'Initialisation du marché...');
      }
      providers = widget.providers ?? await StocksModuleLoader().load();
      walletController = widget.walletController ?? WalletController();
      final stale = providers.isCatchingUp;
      if (!walletController.initialized) {
        await walletController.initialize(
          portfolioMarketValueMinor: providers.portfolioMarketValueMinor,
          persistCardState: !stale,
        );
      } else if (!stale) {
        await walletController.updateFortune(
          checkingCashMinor: providers.checkingCashMinor,
          stocksCashMinor: providers.stocksCashMinor,
          portfolioMarketValueMinor: providers.portfolioMarketValueMinor,
        );
      }
      if (!mounted) {
        if (widget.providers == null) providers.dispose();
        if (widget.walletController == null) walletController.dispose();
        return;
      }
      _ownsProviders = widget.providers == null;
      _ownsWalletController = widget.walletController == null;
      setState(() {
        _providers = providers;
        _walletController = walletController;
      });
      if (providers.isCatchingUp) {
        // Appelé avant le premier rendu : la transaction est réservée avant
        // toute lecture des graphiques et toute action du joueur.
        unawaited(_catchUp(providers, walletController));
      } else if (widget.active) {
        _startTicker(providers);
      }
    } catch (error) {
      if (widget.providers == null) providers?.dispose();
      if (widget.walletController == null) walletController?.dispose();
      if (mounted) setState(() => _initializationError = error);
    }
  }

  Future<void> _catchUp(
    StocksProviders providers,
    WalletController walletController,
  ) async {
    try {
      await providers.catchUp();
      if (!mounted) return;
      await walletController.updateFortune(
        checkingCashMinor: providers.checkingCashMinor,
        stocksCashMinor: providers.stocksCashMinor,
        portfolioMarketValueMinor: providers.portfolioMarketValueMinor,
      );
      if (mounted && widget.active) _startTicker(providers);
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'Solaris offline market catch-up',
        ),
      );
      if (mounted) setState(() => _initializationError = error);
    }
  }

  void _startTicker(StocksProviders providers) {
    _ticker?.stop();
    _ticker = GameTicker(
      interval: const Duration(seconds: StockMarketConfig.defaultTickSeconds),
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
    final walletController = _walletController;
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
    if (providers == null || walletController == null) {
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
      walletController: walletController,
      initialTabIndex: widget.initialTabIndex,
    );
  }

  @override
  void dispose() {
    _ticker?.stop();
    if (_ownsProviders) _providers?.dispose();
    if (_ownsWalletController) _walletController?.dispose();
    super.dispose();
  }
}
