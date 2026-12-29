import 'package:flutter/material.dart';

import '../../application/stocks_providers.dart';
import '../../contracts/stocks_api.dart';
import '../widgets/market_header.dart';
import '../widgets/stock_card_item.dart';
import 'stock_detail_screen.dart';

class StockMarketScreen extends StatefulWidget {
  const StockMarketScreen({
    super.key,
    required this.providers,
    required this.sector,
    required this.sort,
    this.active = true,
  });

  final StocksProviders providers;
  final String sector;
  final String sort;
  final bool active;

  @override
  State<StockMarketScreen> createState() => _StockMarketScreenState();
}

class _StockMarketScreenState extends State<StockMarketScreen> {
  String _query = '';
  String? _group;
  @override
  void initState() {
    super.initState();
    if (widget.active) widget.providers.addListener(_refresh);
  }

  @override
  void didUpdateWidget(covariant StockMarketScreen oldWidget) {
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
    // Une société entièrement rachetée quitte le marché public.
    var quotes = widget.providers.quotes
        .where((quote) => quote.availableShares > 0)
        .toList();
    final advanced = widget.providers.trading != null;
    if (advanced) {
      final query = _query.trim().toLowerCase();
      quotes = quotes
          .where(
            (quote) =>
                (_group == null || quote.stock.sectorGroup == _group) &&
                (query.isEmpty ||
                    quote.stock.ticker.toLowerCase().contains(query) ||
                    quote.stock.name.toLowerCase().contains(query)),
          )
          .toList();
    }
    if (widget.sector != 'Tous') {
      quotes = quotes
          .where((quote) => quote.stock.sector == widget.sector)
          .toList();
    }
    switch (widget.sort) {
      case 'Dividende':
        quotes.sort(
          (a, b) =>
              b.stock.dividendYieldBps.compareTo(a.stock.dividendYieldBps),
        );
        break;
      case 'Volatilité':
        quotes.sort(
          (a, b) =>
              b.stock.volatility.index.compareTo(a.stock.volatility.index),
        );
        break;
      case 'Secteur':
        quotes.sort((a, b) => a.stock.sector.compareTo(b.stock.sector));
        break;
      default:
        quotes.sort((a, b) => b.change24hBps.compareTo(a.change24hBps));
    }
    final list = _buildList(context, quotes);
    if (!advanced) return list;
    return Column(
      children: [
        MarketHeader(
          providers: widget.providers,
          selectedGroup: _group,
          onGroup: (group) => setState(() => _group = group),
          onQuery: (query) => setState(() => _query = query),
        ),
        Expanded(child: list),
      ],
    );
  }

  Widget _buildList(BuildContext context, List<StockQuote> quotes) {
    if (quotes.isEmpty) {
      return const Center(
        child: Text(
          'Aucune action dans ce secteur.',
          style: TextStyle(color: Colors.white70),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      itemCount: quotes.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final quote = quotes[index];
        return StockCardItem(
          key: ValueKey(quote.stock.ticker),
          quote: quote,
          providers: widget.providers,
          rank: index + 1,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  StockDetailScreen(providers: widget.providers, quote: quote),
            ),
          ),
        );
      },
    );
  }
}
