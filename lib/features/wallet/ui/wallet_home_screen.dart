import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../../../core/format/money_format.dart';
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
    required this.onDeposit,
    required this.onWithdraw,
  });

  final WalletController controller;
  final StocksProviders? providers;
  final VoidCallback onOpenServices;
  final VoidCallback onOpenMarket;
  final VoidCallback onOpenPortfolio;
  final VoidCallback onDeposit;
  final VoidCallback onWithdraw;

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
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton(
                              onPressed: onDeposit,
                              style: FilledButton.styleFrom(
                                backgroundColor: walletGold,
                                foregroundColor: Colors.black,
                                minimumSize: const Size.fromHeight(48),
                              ),
                              child: const Text('Dépôt'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: onWithdraw,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(48),
                                side: const BorderSide(color: walletLine),
                              ),
                              child: const Text('Retrait'),
                            ),
                          ),
                        ],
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
                                providers: providers!,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _MarketHighlight(
                                quote: topGainer,
                                positive: true,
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
                                ticker: item.position.stock.ticker,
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
    required this.positive,
    required this.providers,
  });

  final StockQuote quote;
  final bool positive;
  final StocksProviders providers;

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
                child: _WalletCandleSparkline(
                  providers: providers,
                  ticker: quote.stock.ticker,
                  color: color,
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
    required this.providers,
  });

  final String ticker;
  final int changeBps;
  final bool positive;
  final StocksProviders providers;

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
            child: _WalletCandleSparkline(
              providers: providers,
              ticker: ticker,
              color: color,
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

class _WalletCandleSparkline extends StatefulWidget {
  const _WalletCandleSparkline({
    required this.providers,
    required this.ticker,
    required this.color,
  });

  final StocksProviders providers;
  final String ticker;
  final Color color;

  @override
  State<_WalletCandleSparkline> createState() => _WalletCandleSparklineState();
}

class _WalletCandleSparklineState extends State<_WalletCandleSparkline> {
  late Future<List<StockCandle>> _candles;

  @override
  void initState() {
    super.initState();
    _load();
    widget.providers.addListener(_onProvidersChanged);
  }

  @override
  void didUpdateWidget(covariant _WalletCandleSparkline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.providers != widget.providers) {
      oldWidget.providers.removeListener(_onProvidersChanged);
      widget.providers.addListener(_onProvidersChanged);
    }
    if (oldWidget.providers != widget.providers ||
        oldWidget.ticker != widget.ticker) {
      _load();
    }
  }

  void _onProvidersChanged() {
    if (!widget.providers.loading && mounted) {
      setState(_load);
    }
  }

  void _load() {
    _candles = widget.providers.api.getCandles(
      widget.ticker,
      CandleResolution.daily,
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
      final candles = snapshot.data;
      if (candles == null || candles.isEmpty) {
        return Center(child: Container(height: 1, color: walletLine));
      }
      return CustomPaint(
        painter: _WalletCandlePainter(
          closes: [for (final candle in candles) candle.closeMinor],
          color: widget.color,
        ),
        child: const SizedBox.expand(),
      );
    },
  );
}

class _WalletCandlePainter extends CustomPainter {
  const _WalletCandlePainter({required this.closes, required this.color});

  final List<int> closes;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (closes.length < 2 || size.isEmpty) return;
    final minimum = closes.reduce((a, b) => a < b ? a : b);
    final maximum = closes.reduce((a, b) => a > b ? a : b);
    final spread = maximum - minimum;
    final points = <Offset>[];
    for (var index = 0; index < closes.length; index++) {
      final x = size.width * index / (closes.length - 1);
      final y = spread == 0
          ? size.height / 2
          : size.height - size.height * (closes[index] - minimum) / spread;
      points.add(Offset(x, y));
    }
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _WalletCandlePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.closes.length != closes.length ||
      !listEquals(oldDelegate.closes, closes);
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
