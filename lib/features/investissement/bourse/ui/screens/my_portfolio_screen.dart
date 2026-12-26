import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../application/stocks_providers.dart';
import '../../contracts/stocks_api.dart';
import '../widgets/market_sync_banner.dart';
import '../widgets/stock_card_item.dart';
import 'stock_detail_screen.dart';

class MyPortfolioScreen extends StatefulWidget {
  const MyPortfolioScreen({
    super.key,
    required this.providers,
    this.active = true,
    this.showAppBar = false,
  });

  final StocksProviders providers;
  final bool active;
  final bool showAppBar;

  @override
  State<MyPortfolioScreen> createState() => _MyPortfolioScreenState();
}

class _MyPortfolioScreenState extends State<MyPortfolioScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.active) widget.providers.addListener(_refresh);
  }

  @override
  void didUpdateWidget(covariant MyPortfolioScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.providers != widget.providers ||
        oldWidget.active != widget.active) {
      if (oldWidget.active) oldWidget.providers.removeListener(_refresh);
      if (widget.active) {
        widget.providers.addListener(_refresh);
        setState(() {});
      }
    }
  }

  void _refresh() {
    if (mounted && widget.active) setState(() {});
  }

  @override
  void dispose() {
    if (widget.active) widget.providers.removeListener(_refresh);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final positions = List<StockPosition>.of(widget.providers.positions)
      ..sort((left, right) {
        final leftQuote = widget.providers.quotes.firstWhere(
          (quote) => quote.stock.ticker == left.stock.ticker,
        );
        final rightQuote = widget.providers.quotes.firstWhere(
          (quote) => quote.stock.ticker == right.stock.ticker,
        );
        return rightQuote.change24hBps.compareTo(leftQuote.change24hBps);
      });

    final Widget content;
    if (positions.isEmpty) {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.show_chart_rounded,
                color: AppColors.gold,
                size: 36,
              ),
              const SizedBox(height: 12),
              const Text(
                'Aucune action détenue',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Vos actions apparaîtront ici après votre premier achat.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    } else {
      content = ListView.separated(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        itemCount: positions.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final position = positions[index];
          final quote = widget.providers.quotes.firstWhere(
            (item) => item.stock.ticker == position.stock.ticker,
          );
          return StockCardItem(
            key: ValueKey(position.stock.ticker),
            quote: quote,
            providers: widget.providers,
            rank: index + 1,
            positionLabel: position.stock.name,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => StockPositionDetailScreen(
                  providers: widget.providers,
                  position: position,
                  quote: quote,
                ),
              ),
            ),
          );
        },
      );
    }

    if (!widget.showAppBar) return content;
    return Scaffold(
      backgroundColor: const Color(0xFF0A0B0E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A0B0E),
        foregroundColor: Colors.white,
        title: const Text('Mes actions'),
        leading: IconButton(
          tooltip: 'Retour',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: Column(
        children: [
          MarketSyncBanner(providers: widget.providers),
          Expanded(child: content),
        ],
      ),
    );
  }
}
