import 'package:flutter/material.dart';

import '../../../core/engine/game_ticker.dart';
import '../../../core/transfers/transfer_service.dart';
import '../../investissement/bourse/application/stocks_module_loader.dart';
import '../../investissement/bourse/application/stocks_providers.dart';
import '../../investissement/bourse/bourse_module.dart';
import '../state/wallet_controller.dart';
import 'wallet_cards_screen.dart';
import 'wallet_home_screen.dart';
import 'wallet_services_screen.dart';
import 'wallet_widgets.dart';

enum _WalletDestination { wallet, services, cards }

class WalletModule extends StatefulWidget {
  const WalletModule({super.key, this.controller, this.loadProviders});

  final WalletController? controller;
  final Future<StocksProviders> Function()? loadProviders;

  @override
  State<WalletModule> createState() => _WalletModuleState();
}

class _WalletModuleState extends State<WalletModule> {
  late final WalletController _controller =
      widget.controller ?? WalletController();
  StocksProviders? _providers;
  GameTicker? _ticker;
  Object? _loadError;
  bool _loading = true;
  _WalletDestination _destination = _WalletDestination.wallet;

  @override
  void initState() {
    super.initState();
    _loadMarket();
  }

  Future<void> _loadMarket() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      await _controller.initialize();
      final providers =
          await (widget.loadProviders?.call() ?? StocksModuleLoader().load());
      if (!mounted) {
        providers.dispose();
        return;
      }
      providers.addListener(_refresh);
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
      setState(() {
        _providers = providers;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error;
        _loading = false;
      });
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ticker?.stop();
    _providers?.removeListener(_refresh);
    _providers?.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _selectDestination(_WalletDestination destination) {
    setState(() => _destination = destination);
  }

  Future<void> _openBourse({required int initialTabIndex}) async {
    var providers = _providers;
    if (providers == null && _loadError != null) {
      await _loadMarket();
      providers = _providers;
    }
    if (!mounted) return;
    if (providers == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Le marché est encore en cours de chargement.'),
        ),
      );
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => BourseModule(
          providers: providers,
          initialTabIndex: initialTabIndex,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final balance = _providers?.checkingCashMinor;
    final body = switch (_destination) {
      _WalletDestination.wallet => WalletHomeScreen(
        controller: _controller,
        providers: _providers,
        onOpenServices: () => _selectDestination(_WalletDestination.services),
        onOpenMarket: () => _openBourse(initialTabIndex: 0),
        onOpenPortfolio: () => _openBourse(initialTabIndex: 1),
      ),
      _WalletDestination.services => WalletServicesScreen(
        onBack: () => _selectDestination(_WalletDestination.wallet),
        onOpenCards: () => _selectDestination(_WalletDestination.cards),
        transferService: LocalTransferService(),
      ),
      _WalletDestination.cards => WalletCardsScreen(
        controller: _controller,
        balanceMinor: balance,
        onBack: () => _selectDestination(_WalletDestination.services),
      ),
    };

    return PopScope<Object?>(
      canPop: _destination == _WalletDestination.wallet,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_destination == _WalletDestination.cards) {
          _selectDestination(_WalletDestination.services);
        } else if (_destination == _WalletDestination.services) {
          _selectDestination(_WalletDestination.wallet);
        }
      },
      child: Scaffold(
        backgroundColor: walletBackground,
        body: Stack(
          children: [
            Positioned.fill(child: body),
            if (_loading && _providers == null)
              const Align(
                alignment: Alignment.topCenter,
                child: LinearProgressIndicator(
                  minHeight: 2,
                  color: walletGold,
                  backgroundColor: walletSurface,
                ),
              ),
            if (_loadError != null)
              Align(
                alignment: Alignment.topCenter,
                child: _WalletLoadError(
                  error: _loadError!,
                  onRetry: _loadMarket,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _WalletLoadError extends StatelessWidget {
  const _WalletLoadError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF351B18),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              const Icon(Icons.error_outline, color: walletRed, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Marché indisponible : $error',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
              TextButton(onPressed: onRetry, child: const Text('Réessayer')),
            ],
          ),
        ),
      ),
    );
  }
}
