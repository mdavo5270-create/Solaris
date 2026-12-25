import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../application/stocks_providers.dart';

/// Indicateur discret affiché pendant le rattrapage hors-ligne.
class MarketSyncBanner extends StatelessWidget {
  const MarketSyncBanner({super.key, required this.providers});

  final StocksProviders providers;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: providers,
    builder: (context, _) {
      if (!providers.isCatchingUp) return const SizedBox.shrink();
      return Semantics(
        liveRegion: true,
        child: const Padding(
          padding: EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox.square(
                dimension: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.gold,
                ),
              ),
              SizedBox(width: 8),
              Text(
                'Mise à jour des prix…',
                style: TextStyle(color: AppColors.gold, fontSize: 12),
              ),
            ],
          ),
        ),
      );
    },
  );
}
