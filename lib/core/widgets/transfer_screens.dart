import 'package:flutter/material.dart';

import '../format/decimal_input_formatters.dart';
import '../format/money_format.dart';

enum TransferDirection { deposit, withdraw }

enum TransferFailure { insufficientFunds, invalidAmount, suspended }

class TransferOutcome {
  const TransferOutcome.success({
    required this.checkingBalanceMinor,
    required this.moduleBalanceMinor,
  }) : failure = null,
       missingMinor = 0;

  const TransferOutcome.failure(this.failure, {this.missingMinor = 0})
    : checkingBalanceMinor = null,
      moduleBalanceMinor = null;

  final int? checkingBalanceMinor;
  final int? moduleBalanceMinor;
  final TransferFailure? failure;
  final int missingMinor;

  bool get isSuccess => failure == null;
}

class TransferScreenColors {
  const TransferScreenColors({
    required this.background,
    required this.surface,
    required this.accent,
    required this.muted,
    required this.error,
    required this.onAccent,
  });

  final Color background;
  final Color surface;
  final Color accent;
  final Color muted;
  final Color error;
  final Color onAccent;
}

class TransferScreenRequest {
  const TransferScreenRequest({
    required this.direction,
    required this.moduleName,
    required this.moduleBalanceLabel,
    required this.checkingBalanceMinor,
    required this.moduleBalanceMinor,
    required this.colors,
    required this.onTransfer,
    this.secondaryActionLabel,
    this.secondaryScreenBuilder,
  });

  final TransferDirection direction;
  final String moduleName;
  final String moduleBalanceLabel;
  final int checkingBalanceMinor;
  final int moduleBalanceMinor;
  final TransferScreenColors colors;
  final Future<TransferOutcome> Function(int amountMinor) onTransfer;
  final String? secondaryActionLabel;
  final WidgetBuilder? secondaryScreenBuilder;
}

Future<void> openTransferScreen(
  BuildContext context,
  TransferScreenRequest request,
) => Navigator.of(context, rootNavigator: true).push<void>(
  MaterialPageRoute<void>(builder: (_) => TransferFormScreen(request: request)),
);

class TransferFormScreen extends StatefulWidget {
  const TransferFormScreen({super.key, required this.request});

  final TransferScreenRequest request;

  @override
  State<TransferFormScreen> createState() => _TransferFormScreenState();
}

class _TransferFormScreenState extends State<TransferFormScreen> {
  final _amountController = TextEditingController();
  bool _busy = false;

  TransferScreenRequest get _request => widget.request;
  bool get _isDeposit => _request.direction == TransferDirection.deposit;
  int? get _amountMinor => parseLiraToMinor(_amountController.text);
  int get _sourceBalanceMinor =>
      _isDeposit ? _request.checkingBalanceMinor : _request.moduleBalanceMinor;
  bool get _hasValidAmount {
    final amount = _amountMinor;
    return amount != null && amount >= 100 && amount <= _sourceBalanceMinor;
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = _amountMinor;
    if (amount == null || amount < 100) {
      _showResult(
        const TransferOutcome.failure(TransferFailure.invalidAmount),
        amount ?? 0,
      );
      return;
    }
    if (amount > _sourceBalanceMinor) {
      _showResult(
        TransferOutcome.failure(
          TransferFailure.insufficientFunds,
          missingMinor: amount - _sourceBalanceMinor,
        ),
        amount,
      );
      return;
    }

    setState(() => _busy = true);
    TransferOutcome result;
    try {
      result = await _request.onTransfer(amount);
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'Solaris account transfers',
          context: ErrorDescription(
            'while transferring funds for ${_request.moduleName}',
          ),
        ),
      );
      result = const TransferOutcome.failure(TransferFailure.suspended);
    }
    if (mounted) _showResult(result, amount);
  }

  void _showResult(TransferOutcome result, int amountMinor) {
    final navigator = Navigator.of(context, rootNavigator: true);
    navigator.pushAndRemoveUntil<void>(
      MaterialPageRoute<void>(
        builder: (_) => TransferResultScreen(
          request: _request,
          result: result,
          amountMinor: amountMinor,
        ),
      ),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = _request.colors;
    final amount = _amountMinor ?? 0;
    final insufficient = amount > _sourceBalanceMinor;
    final title = _isDeposit ? 'Dépôt' : 'Retrait';

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
                    children: [
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Retour',
                            onPressed: () => Navigator.of(
                              context,
                              rootNavigator: true,
                            ).pop(),
                            icon: const Icon(Icons.chevron_left_rounded),
                            style: IconButton.styleFrom(
                              backgroundColor: colors.surface,
                              foregroundColor: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      TextField(
                        controller: _amountController,
                        autofocus: true,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: false,
                        ),
                        inputFormatters: decimalInputFormatters(2),
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: _isDeposit
                              ? 'Montant à déposer'
                              : 'Montant à retirer',
                          suffixText: 'Lira',
                          filled: true,
                          fillColor: colors.surface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                        ),
                      ),
                      const SizedBox(height: 18),
                      _TransferBalancePanel(
                        colors: colors,
                        rows: [
                          if (_isDeposit)
                            (
                              'Solde Compte Courant',
                              _request.checkingBalanceMinor,
                            )
                          else
                            ('Solde disponible', _request.moduleBalanceMinor),
                          if (_isDeposit)
                            (
                              _request.moduleBalanceLabel,
                              _request.moduleBalanceMinor,
                            )
                          else
                            (
                              'Solde Compte Courant',
                              _request.checkingBalanceMinor,
                            ),
                          ('Frais', 0),
                        ],
                      ),
                      if (insufficient) ...[
                        const SizedBox(height: 12),
                        Text(
                          'Solde insuffisant',
                          style: TextStyle(
                            color: colors.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: !_busy && _hasValidAmount ? _submit : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.accent,
                        foregroundColor: colors.onAccent,
                        disabledBackgroundColor: colors.accent.withValues(
                          alpha: 0.35,
                        ),
                        minimumSize: const Size.fromHeight(54),
                        shape: const StadiumBorder(),
                      ),
                      child: Text(_busy ? 'Traitement…' : title),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TransferBalancePanel extends StatelessWidget {
  const _TransferBalancePanel({required this.colors, required this.rows});

  final TransferScreenColors colors;
  final List<(String, int)> rows;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: colors.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
    ),
    child: Column(
      children: [
        for (var index = 0; index < rows.length; index++) ...[
          if (index > 0) const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  rows[index].$1,
                  style: TextStyle(color: colors.muted, fontSize: 13),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                formatLira(rows[index].$2),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ],
    ),
  );
}

class TransferResultScreen extends StatelessWidget {
  const TransferResultScreen({
    super.key,
    required this.request,
    required this.result,
    required this.amountMinor,
  });

  final TransferScreenRequest request;
  final TransferOutcome result;
  final int amountMinor;

  bool get _success => result.isSuccess;

  String get _title {
    if (_success) return 'Opération réussie';
    return switch (result.failure!) {
      TransferFailure.insufficientFunds => 'Solde insuffisant',
      TransferFailure.invalidAmount => 'Montant invalide',
      TransferFailure.suspended => 'Opérations suspendues',
    };
  }

  String get _message {
    if (!_success) {
      final missing =
          result.failure == TransferFailure.insufficientFunds &&
              result.missingMinor > 0
          ? '\nMontant manquant : ${formatLira(result.missingMinor)}.'
          : '';
      return '${result.failure == TransferFailure.insufficientFunds
          ? 'Solde insuffisant.'
          : result.failure == TransferFailure.invalidAmount
          ? 'Le montant saisi est invalide.'
          : 'Cette opération ne peut pas être effectuée pour le moment.'}$missing\nAucune somme n’a été débitée.';
    }
    return 'Votre compte est à jour.\n'
        'Montant : ${formatLira(amountMinor)}\n'
        'Solde Compte Courant : ${formatLira(result.checkingBalanceMinor!)}\n'
        '${request.moduleBalanceLabel} : ${formatLira(result.moduleBalanceMinor!)}\n'
        'Frais : ${formatLira(0)}';
  }

  void _home(BuildContext context) => Navigator.of(
    context,
    rootNavigator: true,
  ).popUntil((route) => route.isFirst);

  void _openSecondary(BuildContext context) {
    final builder = request.secondaryScreenBuilder;
    if (builder == null) return;
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil<void>(
      MaterialPageRoute<void>(builder: builder),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = request.colors;
    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 92,
                    height: 92,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _success ? colors.accent : colors.error,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      _success ? '✓' : '!',
                      style: TextStyle(
                        color: colors.onAccent,
                        fontSize: 48,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    _title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _message,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.muted,
                      fontSize: 14,
                      height: 1.55,
                    ),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => _home(context),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.accent,
                        foregroundColor: colors.onAccent,
                        minimumSize: const Size.fromHeight(52),
                      ),
                      child: const Text('Retour à l’accueil'),
                    ),
                  ),
                  if (_success && request.secondaryActionLabel != null) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => _openSecondary(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(52),
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                        child: Text(request.secondaryActionLabel!),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
