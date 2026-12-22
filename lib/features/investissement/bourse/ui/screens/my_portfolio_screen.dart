import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../application/stocks_providers.dart';
import '../../contracts/stocks_api.dart';
import '../widgets/stock_card_item.dart';
import 'stock_detail_screen.dart';

class MyPortfolioScreen extends StatelessWidget {
  const MyPortfolioScreen({super.key, required this.providers});

  final StocksProviders providers;

  @override
  Widget build(BuildContext context) {
    final positions = List<StockPosition>.of(providers.positions)
      ..sort((left, right) {
        final leftQuote = providers.quotes.firstWhere(
          (quote) => quote.stock.ticker == left.stock.ticker,
        );
        final rightQuote = providers.quotes.firstWhere(
          (quote) => quote.stock.ticker == right.stock.ticker,
        );
        return rightQuote.change24hBps.compareTo(leftQuote.change24hBps);
      });

    if (positions.isEmpty) {
      return Center(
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
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      itemCount: positions.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final position = positions[index];
        final quote = providers.quotes.firstWhere(
          (item) => item.stock.ticker == position.stock.ticker,
        );
        return StockCardItem(
          quote: quote,
          rank: index + 1,
          positionLabel: position.stock.name,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => StockPositionDetailScreen(
                providers: providers,
                position: position,
                quote: quote,
              ),
            ),
          ),
        );
      },
    );
  }
}
