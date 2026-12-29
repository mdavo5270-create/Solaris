import 'package:flutter/material.dart';

import '../../application/stocks_providers.dart';
import '../../contracts/trading_api.dart';
import '../widgets/market_theme.dart';
import '../widgets/stock_insights.dart';

/// Fil des annonces macro, sectorielles et d'entreprises.
class MarketNewsScreen extends StatelessWidget {
  const MarketNewsScreen({super.key, required this.providers});

  final StocksProviders providers;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: MarketColors.background,
    appBar: AppBar(
      backgroundColor: MarketColors.background,
      title: const Text('Actualités du marché'),
    ),
    body: ListenableBuilder(
      listenable: providers,
      builder: (context, _) => FutureBuilder<List<MarketNews>>(
        future: providers.trading!.getNews(limit: 60),
        builder: (context, snapshot) {
          final news = snapshot.data;
          if (news == null) return const SizedBox.shrink();
          if (news.isEmpty) {
            return const Center(
              child: Text(
                'Aucune annonce pour le moment.',
                style: MarketColors.small,
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: news.length,
            itemBuilder: (context, index) => NewsTile(news: news[index]),
          );
        },
      ),
    ),
  );
}
