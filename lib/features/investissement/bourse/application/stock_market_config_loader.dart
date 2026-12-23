import 'dart:convert';

import 'package:flutter/services.dart';

import '../rules/pricing/stock_market_config.dart';

class StockMarketConfigLoader {
  const StockMarketConfigLoader();

  Future<StockMarketConfig> load() async {
    final source = await rootBundle.loadString(
      'assets/config/stock_market.json',
    );
    final json = jsonDecode(source);
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Configuration du marché invalide.');
    }
    return StockMarketConfig.fromJson(json);
  }
}
