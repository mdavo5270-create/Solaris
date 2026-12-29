import 'package:flutter/material.dart';

import '../../../../../core/format/money_format.dart';
import '../../application/stocks_providers.dart';
import '../../catalog/stock_definition.dart';
import '../../contracts/trading_api.dart';
import '../../rules/analysis/indicators.dart';
import '../../rules/market/order_book.dart';
import 'market_theme.dart';
import 'order_book_view.dart';

/// Carnet d'ordres, fondamentaux et actualités d'une action.
class StockInsights extends StatefulWidget {
  const StockInsights({
    super.key,
    required this.providers,
    required this.stock,
  });

  final StocksProviders providers;
  final StockDefinition stock;

  @override
  State<StockInsights> createState() => _StockInsightsState();
}

class _StockInsightsState extends State<StockInsights> {
  OrderBook? _book;
  Fundamentals? _fundamentals;
  List<MarketNews> _news = const [];

  @override
  void initState() {
    super.initState();
    widget.providers.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.providers.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    if (widget.providers.loading) return;
    final trading = widget.providers.trading!;
    final stock = widget.stock;
    final book = await trading.getOrderBook(stock.ticker);
    final fundamentals = await trading.getFundamentals(stock.ticker);
    final news = await trading.getNews(
      ticker: stock.ticker,
      sectorGroup: stock.sectorGroup,
      limit: 8,
    );
    if (!mounted) return;
    setState(() {
      _book = book;
      _fundamentals = fundamentals;
      _news = news;
    });
  }

  Widget _panel(String title, Widget child) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 14),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: MarketColors.surface,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        child,
      ],
    ),
  );

  Widget _fact(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(child: Text(label, style: MarketColors.small)),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 13)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final book = _book;
    final facts = _fundamentals;
    if (book == null || facts == null) return const SizedBox.shrink();
    final per = facts.priceEarningsX10;
    return Column(
      children: [
        _panel('Carnet d’ordres', OrderBookView(book: book)),
        _panel(
          'Indicateurs fondamentaux',
          Column(
            children: [
              _fact('PER', per == null ? '—' : '${per ~/ 10},${per % 10}'),
              _fact(
                'Capitalisation boursière',
                facts.marketCapMinor.isValidInt
                    ? formatLira(facts.marketCapMinor.toInt())
                    : '—',
              ),
              _fact(
                'Rendement du dividende',
                signedPercent(facts.dividendYieldBps).substring(1),
              ),
              _fact(
                'Bêta',
                '${facts.betaPct ~/ 100},'
                    '${(facts.betaPct % 100).toString().padLeft(2, '0')}',
              ),
              _fact(
                'Flottant restant',
                '${facts.availableShares} / ${facts.floatShares}',
              ),
              _fact('Plus haut 52 sem.', formatLira(facts.high52Minor)),
              _fact('Plus bas 52 sem.', formatLira(facts.low52Minor)),
              _fact('Valeur estimée', formatLira(facts.fundamentalMinor)),
            ],
          ),
        ),
        _panel(
          'Actualités et résultats',
          _news.isEmpty
              ? const Text(
                  'Aucune annonce pour le moment.',
                  style: MarketColors.small,
                )
              : Column(
                  children: [for (final item in _news) NewsTile(news: item)],
                ),
        ),
      ],
    );
  }
}

class NewsTile extends StatelessWidget {
  const NewsTile({super.key, required this.news});

  final MarketNews news;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                news.title,
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
              Text(news.summary, style: MarketColors.small),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          signedPercent(news.severityBps),
          style: TextStyle(
            color: news.severityBps < 0 ? MarketColors.down : MarketColors.up,
            fontSize: 12,
          ),
        ),
      ],
    ),
  );
}
