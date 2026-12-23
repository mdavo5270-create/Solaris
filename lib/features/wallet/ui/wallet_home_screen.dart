import 'package:flutter/material.dart';

import '../../../core/format/money_format.dart';
import '../../../core/widgets/smooth_sparkline.dart';
import '../../investissement/bourse/application/stocks_providers.dart';
import '../../investissement/bourse/contracts/stocks_api.dart';
import '../state/wallet_controller.dart';
import 'wallet_widgets.dart';

class WalletHomeScreen extends StatelessWidget {
  const WalletHomeScreen({
    super.key,
    required this.controller,
    required this.providers,
    required this.onOpenServices,
    required this.onOpenMarket,
    required this.onOpenPortfolio,
  });

  final WalletController controller;
  final StocksProviders? providers;
  final VoidCallback onOpenServices;
  final VoidCallback onOpenMarket;
  final VoidCallback onOpenPortfolio;

  @override
  Widget build(BuildContext context) {
    final checkingBalance = providers?.checkingCashMinor;
    final quotes = providers?.quotes ?? const <StockQuote>[];
    final positions = providers?.positions ?? const <StockPosition>[];
    final sortedMovers = List<StockQuote>.of(quotes)
      ..sort((a, b) => b.change24hBps.compareTo(a.change24hBps));
    final topGainer = sortedMovers.isNotEmpty ? sortedMovers.first : null;
    final topLoser = sortedMovers.isNotEmpty ? sortedMovers.last : null;
    final positionQuotes =
        <({StockPosition position, StockQuote? quote})>[
          for (final position in positions)
            (
              position: position,
              quote: quotes
                  .where((item) => item.stock.ticker == position.stock.ticker)
                  .firstOrNull,
            ),
        ]..sort(
          (a, b) => (b.quote?.change24hBps ?? 0).compareTo(
            a.quote?.change24hBps ?? 0,
          ),
        );

    return ColoredBox(
      color: walletBackground,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: CustomScrollView(
              key: const PageStorageKey('wallet-home'),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(22, 4, 22, 28),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      ListenableBuilder(
                        listenable: controller,
                        builder: (context, _) => WalletCardVisual(
                          card: controller.activeCard,
                          balanceMinor: checkingBalance,
                          onOpenServices: onOpenServices,
                          title: '[Nom du compte-titres]',
                          playerName: controller.currentPlayerName,
                          accountNumber: controller.checkingAccountNumber,
                        ),
                      ),
                      const SizedBox(height: 28),
                      WalletSectionTitle(
                        title: 'Marché des bourses',
                        actionLabel: 'Voir les actions',
                        onAction: onOpenMarket,
                      ),
                      const SizedBox(height: 12),
                      if (providers == null)
                        _LoadingStrip()
                      else if (topGainer == null || topLoser == null)
                        _EmptyStrip(
                          message: 'Les cours du marché arrivent bientôt.',
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              child: _MarketHighlight(
                                quote: topLoser,
                                positive: false,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _MarketHighlight(
                                quote: topGainer,
                                positive: true,
                              ),
                            ),
                          ],
                        ),
                      const SizedBox(height: 27),
                      WalletSectionTitle(
                        title: 'Mes actions',
                        actionLabel: 'Voir les actions',
                        onAction: onOpenPortfolio,
                      ),
                      const SizedBox(height: 12),
                      if (providers == null)
                        _LoadingStrip()
                      else if (positionQuotes.isEmpty)
                        _EmptyPortfolio(onOpenMarket: onOpenMarket)
                      else
                        SizedBox(
                          height: 112,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: positionQuotes.take(4).length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 10),
                            itemBuilder: (context, index) {
                              final item = positionQuotes[index];
                              final quote = item.quote;
                              final positive = (quote?.change24hBps ?? 0) >= 0;
                              return _HoldingTile(
                                ticker: item.position.stock.ticker,
                                changeBps: quote?.change24hBps ?? 0,
                                positive: positive,
                              );
                            },
                          ),
                        ),
                      if (providers == null) ...[
                        const SizedBox(height: 12),
                        Text(
                          checkingBalance == null
                              ? 'Synchronisation du compte…'
                              : 'Solde du compte courant : ${formatLira(checkingBalance)}',
                          style: const TextStyle(
                            color: walletMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MarketHighlight extends StatelessWidget {
  const _MarketHighlight({required this.quote, required this.positive});

  final StockQuote quote;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final color = positive ? walletGreen : walletRed;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: walletSurface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: walletLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            positive ? 'PLUS FORTE HAUSSE' : 'PLUS FORTE BAISSE',
            style: const TextStyle(
              color: walletMuted,
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WalletLogo(ticker: quote.stock.ticker, color: color, size: 37),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      quote.stock.ticker,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      formatLira(quote.priceMinor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: walletMuted, fontSize: 11),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 58,
                height: 36,
                child: WalletSparkline(
                  seed: stableSparklineSeed(
                    quote.stock.ticker,
                    quote.change24hBps,
                  ),
                  color: color,
                  positive: positive,
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Text(
            '${positive ? '↑' : '↓'} ${_percent(quote.change24hBps)}%',
            style: TextStyle(
              color: color,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  String _percent(int basisPoints) =>
      formatPercent(basisPoints.abs()).replaceAll('%', '');
}

class _HoldingTile extends StatelessWidget {
  const _HoldingTile({
    required this.ticker,
    required this.changeBps,
    required this.positive,
  });

  final String ticker;
  final int changeBps;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final color = positive ? walletGreen : walletRed;
    return Container(
      width: 92,
      decoration: BoxDecoration(
        color: walletSurface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: walletLine),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          WalletLogo(ticker: ticker, color: color),
          const SizedBox(height: 8),
          SizedBox(
            width: 55,
            height: 24,
            child: WalletSparkline(
              seed: stableSparklineSeed(ticker, changeBps),
              color: color,
              positive: positive,
            ),
          ),
          Text(
            '${positive ? '↑' : '↓'} ${formatPercent(changeBps.abs())}',
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingStrip extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 92,
      decoration: BoxDecoration(
        color: walletSurface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: walletLine),
      ),
      child: const Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2, color: walletGold),
        ),
      ),
    );
  }
}

class _EmptyStrip extends StatelessWidget {
  const _EmptyStrip({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 72,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: walletSurface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: walletLine),
      ),
      child: Text(
        message,
        style: const TextStyle(color: walletMuted, fontSize: 13),
      ),
    );
  }
}

class _EmptyPortfolio extends StatelessWidget {
  const _EmptyPortfolio({required this.onOpenMarket});

  final VoidCallback onOpenMarket;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: walletSurface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: walletLine),
      ),
      child: Row(
        children: [
          const Icon(Icons.show_chart_rounded, color: walletGold),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Aucune action détenue pour le moment.',
              style: TextStyle(color: walletMuted, fontSize: 12),
            ),
          ),
          TextButton(onPressed: onOpenMarket, child: const Text('Investir')),
        ],
      ),
    );
  }
}
