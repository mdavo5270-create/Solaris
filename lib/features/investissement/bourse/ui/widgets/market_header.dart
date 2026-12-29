import 'package:flutter/material.dart';

import '../../application/stocks_providers.dart';
import '../../catalog/catalog_validator.dart';
import '../../contracts/trading_api.dart';
import '../screens/market_news_screen.dart';
import 'market_theme.dart';

/// Régime, séance, dernière actualité, recherche et filtre par secteur.
class MarketHeader extends StatelessWidget {
  const MarketHeader({
    super.key,
    required this.providers,
    required this.selectedGroup,
    required this.onGroup,
    required this.onQuery,
  });

  final StocksProviders providers;
  final String? selectedGroup;
  final ValueChanged<String?> onGroup;
  final ValueChanged<String> onQuery;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 4, 18, 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FutureBuilder<(MarketOverview, List<MarketNews>)>(
          future: () async {
            final trading = providers.trading!;
            return (
              await trading.getOverview(),
              await trading.getNews(limit: 1),
            );
          }(),
          builder: (context, snapshot) {
            final data = snapshot.data;
            if (data == null) return const SizedBox(height: 36);
            final (overview, news) = data;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${overview.macro.regime.label} · ${overview.session.label}',
                  style: const TextStyle(
                    color: MarketColors.gold,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (news.isNotEmpty)
                  InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => MarketNewsScreen(providers: providers),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        news.first.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MarketColors.small,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        TextField(
          key: const ValueKey('market-search'),
          onChanged: onQuery,
          decoration: const InputDecoration(
            isDense: true,
            prefixIcon: Icon(Icons.search_rounded),
            hintText: 'Ticker ou nom',
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final group in <String?>[
                null,
                ...CatalogValidator.sectorGroups,
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(group ?? 'Tout'),
                    selected: selectedGroup == group,
                    onSelected: (_) => onGroup(group),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
