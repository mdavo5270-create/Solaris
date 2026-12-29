import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/widgets/mobile_page_frame.dart';
import '../../../../wallet/state/wallet_controller.dart';
import '../../../../wallet/ui/wallet_module.dart';
import '../../application/stocks_providers.dart';
import '../widgets/market_sync_banner.dart';
import 'market_news_screen.dart';
import 'my_portfolio_screen.dart';
import 'orders_screen.dart';
import 'stock_market_screen.dart';

enum _BourseDestination { account, market, portfolio }

class BourseHubScreen extends StatefulWidget {
  const BourseHubScreen({
    super.key,
    required this.providers,
    required this.walletController,
    this.initialTabIndex = 0,
  });

  final StocksProviders providers;
  final WalletController walletController;
  final int initialTabIndex;

  @override
  State<BourseHubScreen> createState() => _BourseHubScreenState();
}

class _BourseHubScreenState extends State<BourseHubScreen> {
  late _BourseDestination _destination;
  String _sector = 'Tous';
  String _sort = 'Variation';

  @override
  void initState() {
    super.initState();
    _destination = switch (widget.initialTabIndex) {
      1 => _BourseDestination.market,
      2 => _BourseDestination.portfolio,
      _ => _BourseDestination.account,
    };
    widget.providers.addListener(_refreshFortune);
  }

  void _selectDestination(_BourseDestination destination) {
    if (_destination == destination) return;
    setState(() => _destination = destination);
  }

  Future<void> _refreshFortune() async {
    // Jamais de recalcul des cartes sur des prix anciens.
    if (widget.providers.isCatchingUp) return;
    if (!widget.walletController.initialized) return;
    try {
      await widget.walletController.updateFortune(
        checkingCashMinor: widget.providers.checkingCashMinor,
        stocksCashMinor: widget.providers.stocksWealthCashMinor,
        portfolioMarketValueMinor: widget.providers.portfolioMarketValueMinor,
      );
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'Solaris wallet prestige',
          context: ErrorDescription('while updating total player wealth'),
        ),
      );
    }
  }

  @override
  void dispose() {
    widget.providers.removeListener(_refreshFortune);
    super.dispose();
  }

  Future<void> _showOptions() async {
    final sectors = <String>{
      'Tous',
      ...widget.providers.quotes.map((quote) => quote.stock.sector),
    }.toList();
    var selectedSector = _sector;
    var selectedSort = _sort;
    final selection =
        await showModalBottomSheet<({String sector, String sort})>(
          context: context,
          isScrollControlled: true,
          backgroundColor: AppColors.surface,
          builder: (context) => StatefulBuilder(
            builder: (context, setSheetState) => SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  20 + MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Filtres et compte',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: selectedSector,
                      decoration: const InputDecoration(labelText: 'Secteur'),
                      items: [
                        for (final sector in sectors)
                          DropdownMenuItem(value: sector, child: Text(sector)),
                      ],
                      onChanged: (value) =>
                          setSheetState(() => selectedSector = value ?? 'Tous'),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedSort,
                      decoration: const InputDecoration(labelText: 'Trier par'),
                      items: const [
                        DropdownMenuItem(
                          value: 'Variation',
                          child: Text('Variation 24 h'),
                        ),
                        DropdownMenuItem(
                          value: 'Dividende',
                          child: Text('Rendement dividende'),
                        ),
                        DropdownMenuItem(
                          value: 'Volatilité',
                          child: Text('Volatilité'),
                        ),
                        DropdownMenuItem(
                          value: 'Secteur',
                          child: Text('Secteur'),
                        ),
                      ],
                      onChanged: (value) => setSheetState(
                        () => selectedSort = value ?? 'Variation',
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => Navigator.pop(context, (
                          sector: selectedSector,
                          sort: selectedSort,
                        )),
                        child: const Text('Appliquer'),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
          ),
        );
    if (selection == null || !mounted) return;
    setState(() {
      _sector = selection.sector;
      _sort = selection.sort;
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_destination) {
      _BourseDestination.account => null,
      _BourseDestination.market => 'Marché des actions',
      _BourseDestination.portfolio => 'Mes actions',
    };
    return MobilePageFrame(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: title == null
            ? null
            : AppBar(
                leading: IconButton(
                  tooltip: 'Retour',
                  onPressed: () =>
                      _selectDestination(_BourseDestination.account),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                centerTitle: false,
                title: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                actions: [
                  if (widget.providers.trading != null) ...[
                    IconButton(
                      tooltip: 'Ordres',
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              OrdersScreen(providers: widget.providers),
                        ),
                      ),
                      icon: const Icon(Icons.receipt_long_rounded),
                    ),
                    IconButton(
                      tooltip: 'Actualités',
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              MarketNewsScreen(providers: widget.providers),
                        ),
                      ),
                      icon: const Icon(Icons.newspaper_rounded),
                    ),
                  ],
                  if (_destination == _BourseDestination.market)
                    IconButton(
                      tooltip: 'Filtres et tri',
                      onPressed: _showOptions,
                      icon: const Icon(Icons.tune_rounded),
                    ),
                ],
              ),
        body: Column(
          children: [
            MarketSyncBanner(providers: widget.providers),
            Expanded(
              child: IndexedStack(
                index: _destination.index,
                children: [
                  WalletModule(
                    controller: widget.walletController,
                    providers: widget.providers,
                    onOpenMarket: () =>
                        _selectDestination(_BourseDestination.market),
                    onOpenPortfolio: () =>
                        _selectDestination(_BourseDestination.portfolio),
                  ),
                  StockMarketScreen(
                    providers: widget.providers,
                    sector: _sector,
                    sort: _sort,
                    active: _destination == _BourseDestination.market,
                  ),
                  MyPortfolioScreen(
                    providers: widget.providers,
                    active: _destination == _BourseDestination.portfolio,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
