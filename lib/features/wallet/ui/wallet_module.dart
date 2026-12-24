import 'package:flutter/material.dart';

import '../../../core/widgets/transfer_screens.dart';
import '../../investissement/bourse/application/stocks_providers.dart';
import '../../investissement/bourse/ui/screens/my_portfolio_screen.dart';
import '../state/wallet_controller.dart';
import 'wallet_cards_screen.dart';
import 'wallet_home_screen.dart';
import 'wallet_services_screen.dart';
import 'wallet_widgets.dart';

enum _WalletDestination { wallet, services, cards }

class WalletModule extends StatefulWidget {
  const WalletModule({
    super.key,
    required this.providers,
    required this.onOpenMarket,
    required this.onOpenPortfolio,
    this.controller,
  });

  final StocksProviders providers;
  final WalletController? controller;
  final VoidCallback onOpenMarket;
  final VoidCallback onOpenPortfolio;

  @override
  State<WalletModule> createState() => _WalletModuleState();
}

class _WalletModuleState extends State<WalletModule> {
  late final WalletController _controller =
      widget.controller ?? WalletController();
  late final bool _ownsController = widget.controller == null;
  Object? _loadError;
  bool _loading = false;
  _WalletDestination _destination = _WalletDestination.wallet;

  @override
  void initState() {
    super.initState();
    widget.providers.addListener(_refreshWallet);
    if (!_controller.initialized) _initializeAccount();
  }

  void _refreshWallet() {
    if (mounted && _destination == _WalletDestination.wallet) {
      setState(() {});
    }
  }

  Future<void> _initializeAccount() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      await _controller.initialize(
        portfolioMarketValueMinor: widget.providers.portfolioMarketValueMinor,
      );
      if (mounted) setState(() => _loading = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error;
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    widget.providers.removeListener(_refreshWallet);
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  void _selectDestination(_WalletDestination destination) {
    if (_destination == _WalletDestination.wallet) {
      widget.providers.removeListener(_refreshWallet);
    }
    setState(() => _destination = destination);
    if (destination == _WalletDestination.wallet) {
      widget.providers.addListener(_refreshWallet);
    }
  }

  Future<void> _openStocksTransfer(TransferDirection direction) =>
      openTransferScreen(
        context,
        TransferScreenRequest(
          direction: direction,
          moduleName: 'Compte Titres',
          moduleBalanceLabel: 'Solde Compte Titres',
          checkingBalanceMinor: widget.providers.checkingCashMinor,
          moduleBalanceMinor: widget.providers.stocksCashMinor,
          colors: const TransferScreenColors(
            background: walletBackground,
            surface: walletSurface,
            accent: walletGold,
            muted: walletMuted,
            error: walletRed,
            onAccent: Colors.black,
          ),
          onTransfer: (amountMinor) async {
            final success = direction == TransferDirection.deposit
                ? await widget.providers.deposit(amountMinor)
                : await widget.providers.withdraw(amountMinor);
            if (success) {
              return TransferOutcome.success(
                checkingBalanceMinor: widget.providers.checkingCashMinor,
                moduleBalanceMinor: widget.providers.stocksCashMinor,
              );
            }
            final sourceBalance = direction == TransferDirection.deposit
                ? widget.providers.checkingCashMinor
                : widget.providers.stocksCashMinor;
            return TransferOutcome.failure(
              TransferFailure.insufficientFunds,
              missingMinor: amountMinor > sourceBalance
                  ? amountMinor - sourceBalance
                  : 0,
            );
          },
          secondaryActionLabel: 'Voir mes actions',
          secondaryScreenBuilder: (_) =>
              MyPortfolioScreen(providers: widget.providers),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final balance = widget.providers.stocksCashMinor;
    final body = switch (_destination) {
      _WalletDestination.wallet => WalletHomeScreen(
        controller: _controller,
        providers: widget.providers,
        onOpenServices: () => _selectDestination(_WalletDestination.services),
        onOpenMarket: widget.onOpenMarket,
        onOpenPortfolio: widget.onOpenPortfolio,
        onDeposit: () => _openStocksTransfer(TransferDirection.deposit),
        onWithdraw: () => _openStocksTransfer(TransferDirection.withdraw),
      ),
      _WalletDestination.services => WalletServicesScreen(
        onBack: () => _selectDestination(_WalletDestination.wallet),
        onOpenCards: () => _selectDestination(_WalletDestination.cards),
        onDeposit: () => _openStocksTransfer(TransferDirection.deposit),
        onWithdraw: () => _openStocksTransfer(TransferDirection.withdraw),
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
            if (_loading)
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
                  onRetry: _initializeAccount,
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
