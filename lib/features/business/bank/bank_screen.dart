import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/format/money_format.dart';
import '../ui/widgets/business_widgets.dart';
import 'bank_engine.dart';
import 'bank_repository.dart';

String _money(int amount) => formatLira(amount);

Future<String?> _askName(BuildContext context, String title) async {
  final field = TextEditingController();
  try {
    return await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(controller: field, maxLength: 40),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, field.text),
            child: const Text('Valider'),
          ),
        ],
      ),
    );
  } finally {
    field.dispose();
  }
}

class BankScreen extends StatefulWidget {
  const BankScreen({super.key, this.onChanged, this.repository});

  final Future<void> Function()? onChanged;
  final BankRepository? repository;

  @override
  State<BankScreen> createState() => _BankScreenState();
}

class _BankScreenState extends State<BankScreen> {
  late final BankRepository _repository = widget.repository ?? BankRepository();
  Map<String, Object?>? _bank;
  bool _loading = true;
  bool _details = false;
  DateTime _now = DateTime.now();
  late final Timer _clockTimer;
  late final Timer _refreshTimer;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final previousRemaining = _upgradeRemainingMs;
      setState(() => _now = DateTime.now());
      if (previousRemaining > 0 && _upgradeRemainingMs == 0) {
        unawaited(_load());
      }
    });
    _refreshTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      unawaited(_load());
    });
  }

  @override
  void dispose() {
    _clockTimer.cancel();
    _refreshTimer.cancel();
    super.dispose();
  }

  int get _upgradeRemainingMs {
    final end = _bank?['upgrade_end_ms'] as int? ?? 0;
    return end <= 0 ? 0 : end - _now.millisecondsSinceEpoch;
  }

  Future<void> _load() async {
    try {
      final value = await _repository.advance();
      if (!mounted) return;
      setState(() {
        _bank = value;
        _loading = false;
      });
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'Solaris Bank screen',
        ),
      );
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showMessage(String message) async {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _open() async {
    final name = await _askName(context, 'Nom de la banque');
    if (name == null || !mounted) return;
    final result = await _repository.open(name);
    if (result == BankOpenResult.opened) {
      await widget.onChanged?.call();
    }
    final message = switch (result) {
      BankOpenResult.opened => 'Banque ouverte.',
      BankOpenResult.alreadyActive => 'Tu as déjà une banque active.',
      BankOpenResult.noSlot =>
        'Aucun emplacement libre. Achète un emplacement Business avant d’ouvrir la Banque.',
      BankOpenResult.insufficientFunds =>
        'Solde insuffisant sur le Compte Business.',
      BankOpenResult.invalidName =>
        'Le nom doit contenir au maximum 40 caractères.',
    };
    await _showMessage(message);
    await _load();
  }

  Future<void> _expand() async {
    final message = await _repository.expand();
    if (message != null) await _showMessage(message);
    if (message == null) await widget.onChanged?.call();
    await _load();
  }

  Future<void> _rename() async {
    final name = await _askName(context, 'Nouveau nom');
    if (name == null) return;
    await _repository.rename(name);
    await widget.onChanged?.call();
    await _load();
  }

  Future<void> _confirmClose() async {
    final refund = await _repository.closeRefundPreview();
    if (!mounted || _bank?['status'] != 'active') return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Fermer la Banque ?'),
        content: Text(
          'La clôture remboursera ${_money(refund)} au maximum : '
          'fonds propres restants et bénéfices courus uniquement. '
          'Les dépôts des clients simulés ne sont pas remboursés au joueur, '
          'et aucun bonus ne sera créé.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirmer la clôture'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final paid = await _repository.close();
    await widget.onChanged?.call();
    await _showMessage('Banque fermée : ${_money(paid)} remboursés.');
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _bank == null) {
      return const BusinessScaffold(
        title: 'Banque',
        children: [Center(child: CircularProgressIndicator())],
      );
    }
    final bank = _bank;
    if (bank == null) {
      return BusinessScaffold(
        title: 'Banque',
        children: [
          const Text(
            'Ouvrez une banque pour gérer son coffre et ses opérations.',
          ),
          const SizedBox(height: 12),
          _info('Capital de départ requis', _money(BankRules.openingMinor)),
          FilledButton(onPressed: _open, child: const Text('Ouvrir la Banque')),
        ],
      );
    }
    if (bank['status'] == 'bankrupt') {
      return BusinessScaffold(
        title: 'Faillite bancaire',
        children: [
          const Icon(Icons.warning_amber_rounded, size: 44, color: Colors.red),
          const SizedBox(height: 12),
          const Text(
            'La Banque a fait faillite : ses pertes ont épuisé ses fonds propres. '
            'L’entreprise est clôturée et son emplacement libéré.',
          ),
          const SizedBox(height: 12),
          _info(
            'Solde du Compte Business',
            _money(bank['balance_minor']! as int),
          ),
          FilledButton(
            onPressed: _open,
            child: const Text('Créer une nouvelle Banque'),
          ),
        ],
      );
    }

    int value(String key) => bank[key]! as int;
    final level = value('level');
    final remaining = _upgradeRemainingMs;
    final remainingText = remaining <= 0
        ? ''
        : _durationLabel(Duration(milliseconds: remaining));
    final children = _details
        ? [
            TextButton(
              onPressed: () => setState(() => _details = false),
              child: const Text('‹ Banque'),
            ),
            TextButton.icon(
              onPressed: _rename,
              icon: const Icon(Icons.edit),
              label: const Text('Changer le nom'),
            ),
            _info('Gains nets versés', _money(value('total_paid_minor'))),
            _info('Capital investi', _money(value('invested_minor'))),
            _info(
              'Impôt estimé du dernier cycle',
              _money(value('last_tax_minor')),
            ),
            const Text(
              'À la clôture, seuls les fonds propres restants et bénéfices courus sont remboursés.',
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _confirmClose,
              child: const Text('Fermer l’entreprise'),
            ),
          ]
        : [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: 'Informations',
                icon: const Icon(Icons.settings),
                onPressed: () => setState(() => _details = true),
              ),
            ),
            _info(
              'Revenu net du dernier cycle',
              _money(value('last_net_minor')),
            ),
            _info('Taux bancaires', 'Dépôts 3 % · Crédit 9 %'),
            _info(
              'Coffre-fort (niveau $level)',
              '${_money(value('equity_minor') + value('deposits_minor'))} / '
                  '${_money(BankRules.capacityMinor(level))}',
            ),
            if (level < BankRules.maxLevel) ...[
              _info(
                'Investissement requis',
                _money(BankRules.upgradeCostMinor(level)),
              ),
              if (remaining > 0) _info('Temps restant', remainingText),
              FilledButton(
                onPressed: remaining > 0 ? null : _expand,
                child: Text(
                  remaining > 0
                      ? 'Agrandissement · $remainingText'
                      : 'Agrandir le coffre-fort',
                ),
              ),
            ],
            Text(
              'Solde du Compte Business : ${_money(value('balance_minor'))}',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            const Text('Dernières opérations bancaires'),
            _info('Dépôts attirés', _money(value('last_new_deposits_minor'))),
            _info('Produit des crédits', _money(value('last_credit_minor'))),
            _info('Intérêts versés', _money(value('last_interest_minor'))),
          ];
    return BusinessScaffold(title: bank['name']! as String, children: children);
  }
}

Widget _info(String label, String value) => Padding(
  padding: const EdgeInsets.only(bottom: 8),
  child: BusinessPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ],
    ),
  ),
);

String _durationLabel(Duration duration) {
  final seconds = duration.inSeconds.clamp(0, 1000000000).toInt();
  final days = seconds ~/ Duration.secondsPerDay;
  final hours = seconds ~/ Duration.secondsPerHour % 24;
  final minutes = seconds ~/ Duration.secondsPerMinute % 60;
  final remainingSeconds = seconds % 60;
  return days > 0
      ? '${days}j ${hours}h'
      : '${hours.toString().padLeft(2, '0')}:'
            '${minutes.toString().padLeft(2, '0')}:'
            '${remainingSeconds.toString().padLeft(2, '0')}';
}
