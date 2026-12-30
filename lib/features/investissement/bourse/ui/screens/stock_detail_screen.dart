import 'package:flutter/material.dart';

import '../../../../../core/format/money_format.dart';
import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/widgets/mobile_page_frame.dart';
import '../../application/stocks_providers.dart';
import '../../catalog/stock_definition.dart';
import '../../contracts/stocks_api.dart';
import '../../rules/analysis/indicators.dart';
import '../widgets/market_sync_banner.dart';
import '../widgets/order_bottom_sheet.dart';
import '../widgets/price_candle_chart.dart';
import '../widgets/stock_insights.dart';
import '../widgets/stock_chart_data.dart';
import '../widgets/holding_stock_badge.dart';

class StockDetailScreen extends StatefulWidget {
  const StockDetailScreen({
    super.key,
    required this.providers,
    required this.quote,
  });

  final StocksProviders providers;
  final StockQuote quote;

  @override
  State<StockDetailScreen> createState() => _StockDetailScreenState();
}

class _StockDetailScreenState extends State<StockDetailScreen> {
  static const _periods = StockChartPeriod.values;
  StockChartPeriod _period = StockChartPeriod.day;

  @override
  void didUpdateWidget(covariant StockDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.providers != widget.providers) {
      oldWidget.providers.removeListener(_refresh);
      widget.providers.addListener(_refresh);
    }
  }

  @override
  void initState() {
    super.initState();
    widget.providers.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.providers.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final quote = _currentQuote;
    final stock = quote.stock;
    final positive = quote.change24hBps >= 0;
    final changeMinor = quote.priceMinor * quote.change24hBps ~/ 10000;
    final previousClose = quote.priceMinor - changeMinor;
    final color = positive ? AppColors.positive : AppColors.negative;

    return MobilePageFrame(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Retour',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          title: const SizedBox.shrink(),
          actions: [
            _PersistentFavoriteButton(
              providers: widget.providers,
              ticker: stock.ticker,
            ),
          ],
        ),
        body: Column(
          children: [
            MarketSyncBanner(providers: widget.providers),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 15),
                    child: _StockIntro(
                      stock: stock,
                      priceMinor: quote.priceMinor,
                      previousCloseMinor: previousClose,
                      holdingTarget: quote.holdingTarget,
                      sealedByHolding: quote.sealedByHolding,
                    ),
                  ),
                  _DailyRangeLabels(
                    providers: widget.providers,
                    ticker: stock.ticker,
                    period: _period,
                  ),
                  _HistoricalChart(
                    providers: widget.providers,
                    ticker: stock.ticker,
                    period: _period,
                    height: 204,
                  ),
                  ColoredBox(
                    color: AppColors.surface,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
                      child: Row(
                        children: [
                          for (final period in _periods)
                            Expanded(
                              child: TextButton(
                                onPressed: () =>
                                    setState(() => _period = period),
                                style: TextButton.styleFrom(
                                  foregroundColor: _period == period
                                      ? Colors.black
                                      : AppColors.muted,
                                  backgroundColor: _period == period
                                      ? AppColors.gold
                                      : Colors.transparent,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 7,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: Text(
                                  period.label,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          IconButton(
                            tooltip: 'Réglages du graphique',
                            onPressed: () => _showChartSettings(context),
                            icon: const Icon(Icons.tune_rounded),
                            color: AppColors.gold,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
                    child: Column(
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 22,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Column(
                            children: [
                              Text(
                                formatLira(quote.priceMinor),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 36,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${positive ? '↑' : '↓'} ${formatLira(changeMinor.abs())} (${formatPercent(quote.change24hBps.abs())})  Dernière clôture',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: color, fontSize: 14),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        _InfoCard(
                          title: 'L’entreprise',
                          rows: [
                            (
                              'Capitalisation',
                              formatLira(stock.totalShares * quote.priceMinor),
                            ),
                            (
                              'Actions disponibles',
                              _formatCount(quote.availableShares),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _MetricCard(
                                label: 'Rendement du dividende (période)',
                                value: formatPercent(stock.dividendYieldBps),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _MetricCard(
                                label: 'Cours de l’action',
                                value: formatLira(quote.priceMinor),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.gold,
                              foregroundColor: Colors.black,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed:
                                widget.providers.isCatchingUp ||
                                    quote.sealedByHolding
                                ? null
                                : () => _openOrder(
                                    context,
                                    widget.providers,
                                    stock,
                                    OrderSide.buy,
                                  ),
                            child: Text(
                              quote.sealedByHolding
                                  ? 'Géré par la Holding'
                                  : 'Acheter',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                        if (widget.providers.trading != null)
                          StockInsights(
                            providers: widget.providers,
                            stock: stock,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  StockQuote get _currentQuote => widget.providers.quotes.firstWhere(
    (quote) => quote.stock.ticker == widget.quote.stock.ticker,
    orElse: () => widget.quote,
  );

  Future<void> _showChartSettings(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Période du graphique',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                children: [
                  for (final period in _periods)
                    ChoiceChip(
                      label: Text(period.label),
                      selected: period == _period,
                      onSelected: (_) {
                        setState(() => _period = period);
                        Navigator.pop(context);
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openOrder(
    BuildContext context,
    StocksProviders providers,
    StockDefinition stock,
    OrderSide side,
  ) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    builder: (_) =>
        OrderBottomSheet(providers: providers, stock: stock, side: side),
  );
}

class StockPositionDetailScreen extends StatefulWidget {
  const StockPositionDetailScreen({
    super.key,
    required this.providers,
    required this.position,
    required this.quote,
  });

  final StocksProviders providers;
  final StockPosition position;
  final StockQuote quote;

  @override
  State<StockPositionDetailScreen> createState() =>
      _StockPositionDetailScreenState();
}

class _StockPositionDetailScreenState extends State<StockPositionDetailScreen> {
  static const _periods = StockChartPeriod.values;
  StockChartPeriod _period = StockChartPeriod.day;

  @override
  void didUpdateWidget(covariant StockPositionDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.providers != widget.providers) {
      oldWidget.providers.removeListener(_refresh);
      widget.providers.addListener(_refresh);
    }
  }

  @override
  void initState() {
    super.initState();
    widget.providers.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.providers.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final position = _currentPosition;
    if (position == null) {
      return MobilePageFrame(
        child: Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Retour',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
          ),
          body: const Center(
            child: Text(
              'Cette position a été vendue.',
              style: TextStyle(color: Colors.white70),
            ),
          ),
        ),
      );
    }
    final quote = widget.providers.quotes.firstWhere(
      (item) => item.stock.ticker == position.stock.ticker,
      orElse: () => widget.quote,
    );
    final stock = position.stock;
    final gainMinor = position.unrealizedGainMinor(quote.priceMinor);
    final costMinor = position.quantity * position.averageCostMinor;
    final gainPercentBps = costMinor == 0 ? 0 : gainMinor * 10000 ~/ costMinor;
    final changeMinor = quote.priceMinor * quote.change24hBps ~/ 10000;
    return MobilePageFrame(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Retour',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          title: const SizedBox.shrink(),
          actions: [
            _PersistentFavoriteButton(
              providers: widget.providers,
              ticker: stock.ticker,
            ),
          ],
        ),
        body: Column(
          children: [
            MarketSyncBanner(providers: widget.providers),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 15),
                    child: _StockIntro(
                      stock: stock,
                      priceMinor: quote.priceMinor,
                      previousCloseMinor: quote.priceMinor - changeMinor,
                      holdingTarget: quote.holdingTarget,
                      sealedByHolding: quote.sealedByHolding,
                    ),
                  ),
                  _DailyRangeLabels(
                    providers: widget.providers,
                    ticker: stock.ticker,
                    period: _period,
                  ),
                  _HistoricalChart(
                    providers: widget.providers,
                    ticker: stock.ticker,
                    period: _period,
                    height: 204,
                  ),
                  ColoredBox(
                    color: AppColors.surface,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
                      child: Row(
                        children: [
                          for (final period in _periods)
                            Expanded(
                              child: TextButton(
                                onPressed: () =>
                                    setState(() => _period = period),
                                style: TextButton.styleFrom(
                                  foregroundColor: _period == period
                                      ? Colors.black
                                      : AppColors.muted,
                                  backgroundColor: _period == period
                                      ? AppColors.gold
                                      : Colors.transparent,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 7,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: Text(
                                  period.label,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          IconButton(
                            tooltip: 'Réglages',
                            onPressed: () => _showChartSettings(context),
                            icon: const Icon(Icons.tune_rounded),
                            color: AppColors.gold,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
                    child: Column(
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 22,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Column(
                            children: [
                              Text(
                                formatLira(quote.priceMinor),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 36,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${quote.change24hBps >= 0 ? '↑' : '↓'} ${formatLira(changeMinor.abs())} (${formatPercent(quote.change24hBps.abs())})  Dernière clôture',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: quote.change24hBps >= 0
                                      ? AppColors.positive
                                      : AppColors.negative,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        _InfoCard(
                          title: 'Détail',
                          rows: [
                            ('Coût total', formatLira(costMinor)),
                            (
                              'Plus-value',
                              '${gainMinor >= 0 ? '+' : '−'}${formatLira(gainMinor.abs())} (${formatPercent(gainPercentBps)})',
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _InfoCard(
                          title: 'Ma part dans l’entreprise',
                          rows: [
                            (
                              'Nombre d’actions détenues',
                              _formatCount(position.quantity),
                            ),
                            (
                              'Part de l’entreprise',
                              stock.totalShares == 0
                                  ? '0,00%'
                                  : formatPercent(
                                      position.quantity *
                                          1000000 ~/
                                          stock.totalShares,
                                      decimalPlaces: 4,
                                    ),
                            ),
                            (
                              'Nombre total d’actions',
                              _formatCount(stock.totalShares),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _MetricCard(
                                label: 'Rendement du dividende (période)',
                                value: formatPercent(stock.dividendYieldBps),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _MetricCard(
                                label: 'Cours de l’action',
                                value: formatLira(quote.priceMinor),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.negative,
                            foregroundColor: Colors.black,
                            minimumSize: const Size.fromHeight(52),
                          ),
                          onPressed:
                              widget.providers.isCatchingUp ||
                                  quote.sealedByHolding
                              ? null
                              : () => _openPositionOrder(
                                  context,
                                  position,
                                  OrderSide.sell,
                                ),
                          child: Text(
                            quote.sealedByHolding
                                ? 'Géré par la Holding'
                                : 'Vendre',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        if (widget.providers.trading != null)
                          StockInsights(
                            providers: widget.providers,
                            stock: stock,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  StockPosition? get _currentPosition {
    for (final position in widget.providers.positions) {
      if (position.stock.ticker == widget.position.stock.ticker) {
        return position;
      }
    }
    return null;
  }

  Future<void> _openPositionOrder(
    BuildContext context,
    StockPosition position,
    OrderSide side,
  ) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    builder: (_) => OrderBottomSheet(
      providers: widget.providers,
      stock: position.stock,
      side: side,
    ),
  );

  Future<void> _showChartSettings(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Période du graphique',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                children: [
                  for (final period in _periods)
                    ChoiceChip(
                      label: Text(period.label),
                      selected: period == _period,
                      onSelected: (_) {
                        setState(() => _period = period);
                        Navigator.pop(context);
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PersistentFavoriteButton extends StatefulWidget {
  const _PersistentFavoriteButton({
    required this.providers,
    required this.ticker,
  });

  final StocksProviders providers;
  final String ticker;

  @override
  State<_PersistentFavoriteButton> createState() =>
      _PersistentFavoriteButtonState();
}

class _PersistentFavoriteButtonState extends State<_PersistentFavoriteButton> {
  bool _isFavorite = false;
  bool _loading = true;
  bool _saving = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _loadFavorite();
  }

  Future<void> _loadFavorite() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final isFavorite = await widget.providers.api.isFavorite(widget.ticker);
      if (mounted) setState(() => _isFavorite = isFavorite);
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'Solaris stock favorites',
          context: ErrorDescription('while loading a saved stock favorite'),
        ),
      );
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleFavorite() async {
    final nextFavorite = !_isFavorite;
    setState(() => _saving = true);
    try {
      await widget.providers.api.setFavorite(widget.ticker, nextFavorite);
      if (mounted) setState(() => _isFavorite = nextFavorite);
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'Solaris stock favorites',
          context: ErrorDescription('while saving a stock favorite'),
        ),
      );
      if (mounted) {
        setState(() => _error = error);
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('Impossible d’enregistrer le favori.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: _error == null
        ? (_isFavorite ? 'Retirer des favoris' : 'Ajouter aux favoris')
        : 'Favoris indisponibles. Appuyez pour réessayer.',
    onPressed: _loading || _saving
        ? null
        : _error == null
        ? _toggleFavorite
        : _loadFavorite,
    icon: Icon(
      _error != null
          ? Icons.error_outline
          : _isFavorite
          ? Icons.star_rounded
          : Icons.star_outline_rounded,
    ),
    color: _error == null ? AppColors.gold : AppColors.negative,
  );
}

class _DailyRangeLabels extends StatefulWidget {
  const _DailyRangeLabels({
    required this.providers,
    required this.ticker,
    required this.period,
  });

  final StocksProviders providers;
  final String ticker;
  final StockChartPeriod period;

  @override
  State<_DailyRangeLabels> createState() => _DailyRangeLabelsState();
}

class _DailyRangeLabelsState extends State<_DailyRangeLabels> {
  late Future<List<StockCandle>> _candles;
  int? _lastPriceMinor;
  late int _lastMarketRevision;

  @override
  void initState() {
    super.initState();
    _lastPriceMinor = _currentPriceMinor();
    _lastMarketRevision = widget.providers.marketRevision;
    widget.providers.addListener(_onProvidersChanged);
    _loadCandles();
  }

  @override
  void didUpdateWidget(covariant _DailyRangeLabels oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.providers != widget.providers) {
      oldWidget.providers.removeListener(_onProvidersChanged);
      widget.providers.addListener(_onProvidersChanged);
      _lastPriceMinor = _currentPriceMinor();
      _lastMarketRevision = widget.providers.marketRevision;
    } else if (oldWidget.ticker != widget.ticker) {
      _lastPriceMinor = _currentPriceMinor();
    }
    if (oldWidget.ticker != widget.ticker ||
        oldWidget.period != widget.period ||
        oldWidget.providers != widget.providers) {
      _loadCandles();
    }
  }

  int? _currentPriceMinor() {
    for (final quote in widget.providers.quotes) {
      if (quote.stock.ticker == widget.ticker) return quote.priceMinor;
    }
    return null;
  }

  void _onProvidersChanged() {
    if (!mounted || widget.providers.loading) return;
    final priceMinor = _currentPriceMinor();
    final marketRevision = widget.providers.marketRevision;
    if (priceMinor == _lastPriceMinor &&
        marketRevision == _lastMarketRevision) {
      return;
    }
    _lastPriceMinor = priceMinor;
    _lastMarketRevision = marketRevision;
    setState(_loadCandles);
  }

  void _loadCandles() {
    final period = widget.period;
    _candles = widget.providers.api
        .getCandles(widget.ticker, period.resolution)
        .then((candles) => selectStockChartCandles(period, candles));
  }

  @override
  void dispose() {
    widget.providers.removeListener(_onProvidersChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<StockCandle>>(
    future: _candles,
    builder: (context, snapshot) {
      final candles = snapshot.data ?? const <StockCandle>[];
      final high = candles.isEmpty
          ? null
          : candles
                .map((candle) => candle.highMinor)
                .reduce((a, b) => a > b ? a : b);
      final low = candles.isEmpty
          ? null
          : candles
                .map((candle) => candle.lowMinor)
                .reduce((a, b) => a < b ? a : b);
      final unavailable = snapshot.hasError ? 'Historique indisponible' : null;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Tooltip(
              message: unavailable ?? 'Plus haut sur ${widget.period.label}',
              child: _RangeLabel(
                label: 'MAX',
                value: high == null ? '—' : formatLira(high),
              ),
            ),
            Tooltip(
              message: unavailable ?? 'Plus bas sur ${widget.period.label}',
              child: _RangeLabel(
                label: 'MIN',
                value: low == null ? '—' : formatLira(low),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _HistoricalChart extends StatefulWidget {
  const _HistoricalChart({
    required this.providers,
    required this.ticker,
    required this.period,
    required this.height,
  });

  final StocksProviders providers;
  final String ticker;
  final StockChartPeriod period;
  final double height;

  @override
  State<_HistoricalChart> createState() => _HistoricalChartState();
}

class _HistoricalChartState extends State<_HistoricalChart> {
  bool _sma20 = true;
  bool _sma50 = false;
  bool _volume = true;
  late Future<List<StockCandle>> _candles;
  int? _lastPriceMinor;
  late int _lastMarketRevision;

  @override
  void initState() {
    super.initState();
    _lastPriceMinor = _currentPriceMinor();
    _lastMarketRevision = widget.providers.marketRevision;
    widget.providers.addListener(_onProvidersChanged);
    _loadCandles();
  }

  @override
  void didUpdateWidget(covariant _HistoricalChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.providers != widget.providers) {
      oldWidget.providers.removeListener(_onProvidersChanged);
      widget.providers.addListener(_onProvidersChanged);
      _lastPriceMinor = _currentPriceMinor();
      _lastMarketRevision = widget.providers.marketRevision;
    } else if (oldWidget.ticker != widget.ticker) {
      _lastPriceMinor = _currentPriceMinor();
    }
    if (oldWidget.ticker != widget.ticker ||
        oldWidget.period != widget.period ||
        oldWidget.providers != widget.providers) {
      _loadCandles();
    }
  }

  int? _currentPriceMinor() {
    for (final quote in widget.providers.quotes) {
      if (quote.stock.ticker == widget.ticker) return quote.priceMinor;
    }
    return null;
  }

  void _onProvidersChanged() {
    if (!mounted || widget.providers.loading) return;
    final priceMinor = _currentPriceMinor();
    final marketRevision = widget.providers.marketRevision;
    if (priceMinor == _lastPriceMinor &&
        marketRevision == _lastMarketRevision) {
      return;
    }
    _lastPriceMinor = priceMinor;
    _lastMarketRevision = marketRevision;
    setState(_loadCandles);
  }

  void _loadCandles() {
    final period = widget.period;
    _candles = widget.providers.api
        .getCandles(widget.ticker, period.resolution)
        .then((candles) => selectStockChartCandles(period, candles));
  }

  @override
  void dispose() {
    widget.providers.removeListener(_onProvidersChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<StockCandle>>(
    future: _candles,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return SizedBox(
          height: widget.height,
          child: Center(
            child: Text(
              'Impossible de charger l’historique : ${snapshot.error}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70),
            ),
          ),
        );
      }
      if (!snapshot.hasData) {
        return SizedBox(
          height: widget.height,
          child: const Center(child: CircularProgressIndicator()),
        );
      }
      if (widget.providers.trading == null) {
        return PriceCandleChart(height: widget.height, candles: snapshot.data!);
      }
      final candles = snapshot.data!;
      final closes = [for (final c in candles) c.closeMinor];
      return Column(
        children: [
          PriceCandleChart(
            height: widget.height,
            candles: candles,
            showVolume: _volume,
            overlays: [
              if (_sma20)
                (
                  values: simpleMovingAverage(closes, 20),
                  color: AppColors.gold,
                ),
              if (_sma50)
                (
                  values: simpleMovingAverage(closes, 50),
                  color: const Color(0xFF60A5FA),
                ),
            ],
          ),
          Wrap(
            spacing: 8,
            children: [
              FilterChip(
                label: const Text('SMA 20'),
                selected: _sma20,
                onSelected: (value) => setState(() => _sma20 = value),
              ),
              FilterChip(
                label: const Text('SMA 50'),
                selected: _sma50,
                onSelected: (value) => setState(() => _sma50 = value),
              ),
              FilterChip(
                label: const Text('Volume'),
                selected: _volume,
                onSelected: (value) => setState(() => _volume = value),
              ),
            ],
          ),
        ],
      );
    },
  );
}

class _StockIntro extends StatelessWidget {
  const _StockIntro({
    required this.stock,
    required this.priceMinor,
    required this.previousCloseMinor,
    required this.holdingTarget,
    required this.sealedByHolding,
  });

  final StockDefinition stock;
  final int priceMinor;
  final int previousCloseMinor;
  final bool holdingTarget;
  final bool sealedByHolding;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(15),
        ),
        alignment: Alignment.center,
        child: Text(
          stock.ticker.substring(0, stock.ticker.length.clamp(1, 4)),
          style: const TextStyle(
            color: AppColors.gold,
            fontSize: 12,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      const SizedBox(width: 13),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              stock.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Row(
              children: [
                Text(
                  stock.ticker,
                  style: const TextStyle(color: AppColors.muted, fontSize: 13),
                ),
                if (holdingTarget || sealedByHolding) ...[
                  const SizedBox(width: 7),
                  Flexible(
                    child: HoldingStockBadge(
                      isTarget: holdingTarget,
                      isSealed: sealedByHolding,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
      const SizedBox(width: 8),
      Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const Text(
            'Dernière clôture',
            style: TextStyle(color: AppColors.muted, fontSize: 10),
          ),
          Text(
            formatLira(previousCloseMinor),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    ],
  );
}

class _RangeLabel extends StatelessWidget {
  const _RangeLabel({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFF14171F),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Text(
        '$label  $value',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.rows});

  final String title;
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    row.$1,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 13,
                    ),
                  ),
                ),
                Flexible(
                  child: Text(
                    row.$2,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    height: 108,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(19),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );
}

String _formatCount(int value) => value.toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+(?!\d))'),
  (_) => ' ',
);
