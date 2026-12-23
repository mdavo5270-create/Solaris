import 'package:flutter/material.dart';

import '../../../../../core/format/money_format.dart';
import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/widgets/mobile_page_frame.dart';
import '../../application/stocks_providers.dart';
import 'my_portfolio_screen.dart';
import 'stock_market_screen.dart';

class BourseHubScreen extends StatefulWidget {
  const BourseHubScreen({
    super.key,
    required this.providers,
    this.initialTabIndex = 0,
  });

  final StocksProviders providers;
  final int initialTabIndex;

  @override
  State<BourseHubScreen> createState() => _BourseHubScreenState();
}

class _BourseHubScreenState extends State<BourseHubScreen> {
  late final bool _showMarket;
  String _sector = 'Tous';
  String _sort = 'Variation';

  @override
  void initState() {
    super.initState();
    _showMarket = widget.initialTabIndex.clamp(0, 1) == 0;
    widget.providers.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.providers.removeListener(_refresh);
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
    final title = _showMarket ? 'Marché des bourses' : 'Mes actions';
    return MobilePageFrame(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          centerTitle: false,
          leading: IconButton(
            tooltip: 'Retour',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          title: Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          actions: [
            if (_showMarket)
              IconButton(
                tooltip: 'Filtres, tri et virements',
                onPressed: _showOptions,
                icon: const Icon(Icons.tune_rounded),
              ),
          ],
        ),
        body: _showMarket
            ? StockMarketScreen(
                providers: widget.providers,
                sector: _sector,
                sort: _sort,
              )
            : MyPortfolioScreen(providers: widget.providers),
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
