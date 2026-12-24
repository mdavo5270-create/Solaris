import 'package:flutter/material.dart';

import '../../../../../core/format/decimal_input_formatters.dart';
import '../../../../../core/format/money_format.dart';
import '../immo_theme.dart';
import 'immo_widgets.dart';

Future<int?> askAmount(BuildContext context, {required String title}) =>
    showModalBottomSheet<int>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: ImmoColors.card,
      builder: (context) => _AmountSheet(title: title),
    );

class _AmountSheet extends StatefulWidget {
  const _AmountSheet({required this.title});

  final String title;

  @override
  State<_AmountSheet> createState() => _AmountSheetState();
}

class _AmountSheetState extends State<_AmountSheet> {
  final _input = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _submit() {
    final amount = parseLiraToMinor(_input.text);
    if (amount == null || amount < 100) {
      setState(() => _error = 'Saisissez un montant valide.');
      return;
    }
    Navigator.pop(context, amount);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      20,
      20,
      20 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _input,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: decimalInputFormatters(2),
          decoration: InputDecoration(
            labelText: 'Montant',
            suffixText: 'Lira',
            errorText: _error,
          ),
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 14),
        ImmoButton(label: 'Confirmer', onPressed: _submit),
      ],
    ),
  );
}
