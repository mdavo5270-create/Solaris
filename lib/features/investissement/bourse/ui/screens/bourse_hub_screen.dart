import 'package:flutter/material.dart';

import '../../../../../core/format/money_format.dart';
import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/widgets/mobile_page_frame.dart';
import '../../../../wallet/state/wallet_controller.dart';
import '../../../../wallet/ui/wallet_module.dart';
import '../../application/stocks_providers.dart';
import 'my_portfolio_screen.dart';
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
    if (!widget.walletController.initialized) return;
    try {
      await widget.walletController.updateFortune(
        checkingCashMinor: widget.providers.checkingCashMinor,
        stocksCashMinor: widget.providers.stocksCashMinor,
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
        await showModalBottomSheet<
          ({String sector, String sort, String? transfer})
        >(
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
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context, (
                              sector: selectedSector,
                              sort: selectedSort,
                              transfer: 'deposit',
                            )),
                            child: const Text('Dépôt'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context, (
                              sector: selectedSector,
                              sort: selectedSort,
                              transfer: 'withdraw',
                            )),
                            child: const Text('Retrait'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: () => Navigator.pop(context, (
                              sector: selectedSector,
                              sort: selectedSort,
                              transfer: null,
                            )),
                            child: const Text('Appliquer'),
                          ),
                        ),
                      ],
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
    final transfer = selection.transfer;
    if (transfer != null) await _transfer(deposit: transfer == 'deposit');
  }

  Future<void> _transfer({required bool deposit}) async {
    final amount = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (context) => _TransferSheet(deposit: deposit),
    );
    if (amount == null || !mounted) return;
    final success = deposit
        ? await widget.providers.deposit(amount)
        : await widget.providers.withdraw(amount);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Virement effectué'
              : 'Virement refusé : solde insuffisant ou montant invalide.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_destination) {
      _BourseDestination.account => 'Bourse',
      _BourseDestination.market => 'Marché des actions',
      _BourseDestination.portfolio => 'Mes actions',
    };
    return MobilePageFrame(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          centerTitle: false,
          title: Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          actions: [
            if (_destination == _BourseDestination.market)
              IconButton(
                tooltip: 'Filtres, tri et virements',
                onPressed: _showOptions,
                icon: const Icon(Icons.tune_rounded),
              ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SegmentedButton<_BourseDestination>(
                segments: const [
                  ButtonSegment(
                    value: _BourseDestination.account,
                    icon: Icon(Icons.account_balance_wallet_outlined),
                    label: Text('Compte'),
                  ),
                  ButtonSegment(
                    value: _BourseDestination.market,
                    icon: Icon(Icons.show_chart_rounded),
                    label: Text('Marché'),
                  ),
                  ButtonSegment(
                    value: _BourseDestination.portfolio,
                    icon: Icon(Icons.pie_chart_outline_rounded),
                    label: Text('Mes actions'),
                  ),
                ],
                selected: {_destination},
                onSelectionChanged: (selection) =>
                    _selectDestination(selection.first),
              ),
            ),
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

class _TransferSheet extends StatefulWidget {
  const _TransferSheet({required this.deposit});

  final bool deposit;

  @override
  State<_TransferSheet> createState() => _TransferSheetState();
}

class _TransferSheetState extends State<_TransferSheet> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final amountMinor = parseLiraToMinor(_controller.text);
    if (amountMinor == null || amountMinor < 100) {
      setState(() => _error = 'Saisissez un montant valide.');
      return;
    }
    Navigator.pop(context, amountMinor);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.deposit
                ? 'Dépôt vers la Bourse'
                : 'Retrait vers le Compte Courant',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Montant',
              suffixText: 'Lira',
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _submit,
              child: const Text('Confirmer'),
            ),
          ),
        ],
      ),
    ),
  );
}
