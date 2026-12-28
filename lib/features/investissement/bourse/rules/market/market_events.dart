import '../../catalog/stock_definition.dart';
import 'int_math.dart';
import 'market_random.dart';

enum MarketEventType {
  earningsBeat('earnings_beat'),
  earningsMiss('earnings_miss'),
  productLaunch('product_launch'),
  scandal('scandal'),
  buyback('buyback'),
  sectorBoom('sector_boom'),
  macroShock('macro_shock'),
  dividendHike('dividend_hike'),
  dividendCut('dividend_cut');

  const MarketEventType(this.code);

  final String code;

  static MarketEventType fromCode(String code) =>
      values.firstWhere((type) => type.code == code);
}

class MarketEvent {
  const MarketEvent({
    required this.tick,
    required this.type,
    required this.severityBps,
    required this.title,
    required this.summary,
    this.ticker,
    this.sectorGroup,
  });

  final int tick;
  final MarketEventType type;

  /// Signé : positif pour une bonne nouvelle.
  final int severityBps;
  final String title;
  final String summary;
  final String? ticker;
  final String? sectorGroup;
}

/// Annonces générées par la graine : résultats « trimestriels » échelonnés,
/// nouvelles d'entreprise, envolées sectorielles et chocs macro.
class MarketEventGenerator {
  MarketEventGenerator(this.seed, this.catalog)
    : _resultsOffsets = [
        for (final stock in catalog)
          MarketRandom.next(seed, MarketRandom.key(stock.ticker), 0, 7) %
              quarterTicks,
      ],
      _sectors = ({for (final s in catalog) s.sectorGroup}.toList()..sort());

  /// Un « trimestre » de jeu : 10 h réelles.
  static const quarterTicks = 720;

  static final _key = MarketRandom.key('events');

  final int seed;
  final List<StockDefinition> catalog;
  final List<int> _resultsOffsets;
  final List<String> _sectors;

  int _roll(int tick, int salt) => MarketRandom.next(seed, _key, tick, salt);

  List<MarketEvent> at(int tick) {
    if (catalog.isEmpty || tick <= 0) return const [];
    final events = <MarketEvent>[];

    for (var i = 0; i < catalog.length; i++) {
      if ((tick + _resultsOffsets[i]) % quarterTicks != 0) continue;
      final stock = catalog[i];
      final draw = MarketRandom.signed(
        seed,
        MarketRandom.key(stock.ticker),
        tick,
        11,
      );
      final good = draw >= 0;
      final severity = (120 + draw.abs() * 330 ~/ 10000) * (good ? 1 : -1);
      events.add(
        MarketEvent(
          tick: tick,
          type: good
              ? MarketEventType.earningsBeat
              : MarketEventType.earningsMiss,
          severityBps: severity,
          ticker: stock.ticker,
          sectorGroup: stock.sectorGroup,
          title: good
              ? '${stock.ticker} dépasse les attentes'
              : '${stock.ticker} déçoit le marché',
          summary:
              'Résultats trimestriels de ${stock.name} '
              '${good ? 'supérieurs' : 'inférieurs'} au consensus.',
        ),
      );
    }

    if (_roll(tick, 1) % 1000 < 30) {
      final stock = catalog[_roll(tick, 2) % catalog.length];
      final size = 80 + _roll(tick, 3) % 220;
      var kind = _roll(tick, 4) % 5;
      if (kind >= 3 && stock.dividendYieldBps == 0) kind = 0;
      final (type, severity, title, summary) = switch (kind) {
        0 => (
          MarketEventType.productLaunch,
          size,
          '${stock.ticker} lance un nouveau produit',
          '${stock.name} élargit son offre.',
        ),
        1 => (
          MarketEventType.scandal,
          -size * 2,
          'Polémique autour de ${stock.ticker}',
          '${stock.name} est mise en cause.',
        ),
        2 => (
          MarketEventType.buyback,
          size ~/ 2 + 40,
          '${stock.ticker} rachète ses actions',
          '${stock.name} annonce un programme de rachat.',
        ),
        3 => (
          MarketEventType.dividendHike,
          size ~/ 3 + 30,
          '${stock.ticker} relève son dividende',
          '${stock.name} augmente son rendement de 10 %.',
        ),
        _ => (
          MarketEventType.dividendCut,
          -size ~/ 2 - 40,
          '${stock.ticker} réduit son dividende',
          '${stock.name} diminue son rendement de 15 %.',
        ),
      };
      events.add(
        MarketEvent(
          tick: tick,
          type: type,
          severityBps: clampInt(severity, -600, 450),
          ticker: stock.ticker,
          sectorGroup: stock.sectorGroup,
          title: title,
          summary: summary,
        ),
      );
    }

    if (_roll(tick, 5) % 1000 < 4) {
      final sector = _sectors[_roll(tick, 6) % _sectors.length];
      events.add(
        MarketEvent(
          tick: tick,
          type: MarketEventType.sectorBoom,
          severityBps: 80 + _roll(tick, 7) % 130,
          sectorGroup: sector,
          title: 'Envolée du secteur $sector',
          summary: 'La demande soutient l’ensemble du secteur.',
        ),
      );
    }

    if (_roll(tick, 8) % 1500 == 0) {
      events.add(
        MarketEvent(
          tick: tick,
          type: MarketEventType.macroShock,
          severityBps: -(80 + _roll(tick, 9) % 170),
          title: 'Choc macroéconomique',
          summary: 'Les marchés reculent face à l’incertitude.',
        ),
      );
    }
    return events;
  }
}
