import 'package:flutter/material.dart';

import '../../../core/format/money_format.dart';
import '../../investissement/bourse/application/stocks_providers.dart';
import '../../investissement/bourse/contracts/stocks_api.dart';
import '../../investissement/bourse/ui/screens/stock_detail_screen.dart';
import '../../investissement/bourse/ui/widgets/stock_candle_sparkline.dart';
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
    final stocksBalance = providers?.stocksCashMinor;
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
                          balanceMinor: stocksBalance,
                          onOpenServices: onOpenServices,
                          title: 'Compte Titres',
                          playerName: controller.currentPlayerName,
                          accountNumber: controller.stocksAccountNumber,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const SizedBox(height: 8),
                      WalletSectionTitle(
                        title: 'Marché des bourses',
                        actionLabel: 'Voir les actions',
                        onAction: onOpenMarket,
                      ),
                      const SizedBox(height: 12),
                      if (providers == null)
                        _LoadingStrip()
                      else if (topGainer == null || topLoser == null)
                        _EmptyStrip(message: 'Aucun cours disponible.')
                      else
                        Row(
                          children: [
                            Expanded(
                              child: _MarketHighlight(
                                quote: topLoser,
                                label: 'PLUS FORTE BAISSE',
                                positive: topLoser.change24hBps >= 0,
                                providers: providers!,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _MarketHighlight(
                                quote: topGainer,
                                label: 'PLUS FORTE HAUSSE',
                                positive: topGainer.change24hBps >= 0,
                                providers: providers!,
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
                                position: item.position,
                                quote: item.quote,
                                changeBps: quote?.change24hBps ?? 0,
                                positive: positive,
                                providers: providers!,
                              );
                            },
                          ),
                        ),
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
  const _MarketHighlight({
    required this.quote,
    required this.label,
    required this.positive,
    required this.providers,
  });

  final StockQuote quote;
  final String label;
  final bool positive;
  final StocksProviders providers;

  @override
  Widget build(BuildContext context) {
    final color = positive ? walletGreen : walletRed;
    return Material(
      color: walletSurface,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        key: ValueKey('wallet-market-${quote.stock.ticker}'),
        borderRadius: BorderRadius.circular(17),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                StockDetailScreen(providers: providers, quote: quote),
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: walletLine),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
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
                  WalletLogo(
                    ticker: quote.stock.ticker,
                    color: color,
                    size: 37,
                  ),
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
                          style: const TextStyle(
                            color: walletMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 58,
                    height: 36,
                    child: _WalletCandleSparkline(
                      providers: providers,
                      ticker: quote.stock.ticker,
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
        ),
      ),
    );
  }

  String _percent(int basisPoints) =>
      formatPercent(basisPoints.abs()).replaceAll('%', '');
}

class _HoldingTile extends StatelessWidget {
  const _HoldingTile({
    required this.position,
    required this.quote,
    required this.changeBps,
    required this.positive,
    required this.providers,
  });

  final StockPosition position;
  final StockQuote? quote;
  final int changeBps;
  final bool positive;
  final StocksProviders providers;

  @override
  Widget build(BuildContext context) {
    final color = positive ? walletGreen : walletRed;
    final ticker = position.stock.ticker;
    final positionQuote = quote;
    return Material(
      color: walletSurface,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        key: ValueKey('wallet-holding-$ticker'),
        borderRadius: BorderRadius.circular(17),
        onTap: positionQuote == null
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => StockPositionDetailScreen(
                    providers: providers,
                    position: position,
                    quote: positionQuote,
                  ),
                ),
              ),
        child: Container(
          width: 92,
          decoration: BoxDecoration(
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
                child: _WalletCandleSparkline(
                  providers: providers,
                  ticker: ticker,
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
        ),
      ),
    );
  }
}

class _WalletCandleSparkline extends StatefulWidget {
  const _WalletCandleSparkline({required this.providers, required this.ticker});

  final StocksProviders providers;
  final String ticker;

  @override
  State<_WalletCandleSparkline> createState() => _WalletCandleSparklineState();
}

class _WalletCandleSparklineState extends State<_WalletCandleSparkline> {
  late Future<List<StockCandle>> _candles;
  int? _lastPriceMinor;
  late int _lastMarketRevision;

  @override
  void initState() {
    super.initState();
    _lastPriceMinor = _currentPriceMinor();
    _lastMarketRevision = widget.providers.marketRevision;
    _load();
    widget.providers.addListener(_onProvidersChanged);
  }

  @override
  void didUpdateWidget(covariant _WalletCandleSparkline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.providers != widget.providers) {
      oldWidget.providers.removeListener(_onProvidersChanged);
      widget.providers.addListener(_onProvidersChanged);
      _lastPriceMinor = _currentPriceMinor();
      _lastMarketRevision = widget.providers.marketRevision;
    }
    if (oldWidget.providers != widget.providers ||
        oldWidget.ticker != widget.ticker) {
      if (oldWidget.ticker != widget.ticker) {
        _lastPriceMinor = _currentPriceMinor();
      }
      _load();
    }
  }

  void _onProvidersChanged() {
    if (!mounted || widget.providers.loading) return;
    final priceMinor = _currentPriceMinor();
    final marketRevision = widget.providers.marketRevision;
    if (priceMinor == _lastPriceMinor &&
        marketRevision == _lastMarketRevision) {
      return;
    }
    _lastPriceMinor = priceMinor;
    _lastMarketRevision = marketRevision;
    setState(_load);
  }

  int? _currentPriceMinor() {
    for (final quote in widget.providers.quotes) {
      if (quote.stock.ticker == widget.ticker) return quote.priceMinor;
    }
    return null;
  }

  void _load() {
    _candles = widget.providers.api.getCandles(
      widget.ticker,
      CandleResolution.fiveMinutes,
    );
  }

  @override
  void dispose() {
    widget.providers.removeListener(_onProvidersChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<StockCandle>>(
    future: _candles,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Tooltip(
          message: 'Graphique indisponible : ${snapshot.error}',
          child: const Icon(
            Icons.show_chart_rounded,
            size: 15,
            color: walletMuted,
          ),
        );
      }
      final quote = widget.providers.quotes
          .where((item) => item.stock.ticker == widget.ticker)
          .firstOrNull;
      if (quote == null) {
        return const Center(
          child: Icon(Icons.show_chart_rounded, size: 15, color: walletMuted),
        );
      }
      return StockCandleSparkline(candles: snapshot.data ?? const []);
    },
  );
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
