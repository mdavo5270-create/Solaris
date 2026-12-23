import 'package:flutter/material.dart';

import '../../application/stocks_providers.dart';
import '../../contracts/stocks_api.dart';
import '../widgets/stock_card_item.dart';
import 'stock_detail_screen.dart';

class StockMarketScreen extends StatelessWidget {
  const StockMarketScreen({
    super.key,
    required this.providers,
    required this.sector,
    required this.sort,
  });

  final StocksProviders providers;
  final String sector;
  final String sort;

  @override
  Widget build(BuildContext context) {
    var quotes = List<StockQuote>.of(providers.quotes);
    if (sector != 'Tous') {
      quotes = quotes.where((quote) => quote.stock.sector == sector).toList();
    }
    switch (sort) {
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
          quote: quote,
          rank: index + 1,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  StockDetailScreen(providers: providers, quote: quote),
            ),
          ),
        );
      },
    );
  }
}
