import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/database/daos/account_dao.dart';
import '../../core/database/database_constants.dart';
import '../../core/engine/account_balance_events.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/mobile_page_frame.dart';
import 'ui/screens/hub_home_screen.dart';

class HubModule extends StatefulWidget {
  const HubModule({super.key, this.accountDao, this.active = true});

  final AccountDao? accountDao;
  final bool active;

  @override
  State<HubModule> createState() => _HubModuleState();
}

class _HubModuleState extends State<HubModule> {
  late AccountDao _accountDao;
  HubAccountSummary? _checkingAccount;
  List<HubAccountSummary> _otherAccounts = const [];
  Object? _error;
  bool _loading = true;
  int _requestId = 0;
  late final StreamSubscription<void> _accountUpdates;

  @override
  void initState() {
    super.initState();
    _accountDao = widget.accountDao ?? AccountDao();
    _accountUpdates = AccountBalanceEvents.stream.listen((_) {
      unawaited(_refresh());
    });
    _refresh();
  }

  @override
  void dispose() {
    unawaited(_accountUpdates.cancel());
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant HubModule oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.accountDao != widget.accountDao) {
      _accountDao = widget.accountDao ?? AccountDao();
      _refresh();
    } else if (!oldWidget.active && widget.active) {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    final requestId = ++_requestId;
    if (_checkingAccount == null && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    } else if (mounted) {
      setState(() => _error = null);
    }

    try {
      final rows = await _accountDao.getAccounts();
      final accounts = {for (final row in rows) row['id'] as String: row};
      final checking = _summaryFor(
        accounts,
        DatabaseConstants.accountChecking,
        'Compte courant',
      );
      final otherAccounts = [
        _summaryFor(accounts, DatabaseConstants.accountStocks, 'Compte Titres'),
        _summaryFor(
          accounts,
          DatabaseConstants.accountImmobilier,
          'Compte Immobilier',
        ),
        _summaryFor(accounts, DatabaseConstants.accountCrypto, 'Compte Crypto'),
        _summaryFor(
          accounts,
          DatabaseConstants.accountBusiness,
          'Compte Business',
        ),
      ];
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _checkingAccount = checking;
        _otherAccounts = otherAccounts;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  HubAccountSummary _summaryFor(
    Map<String, Map<String, Object?>> accounts,
    String id,
    String label,
  ) {
    final account = accounts[id];
    if (account == null) {
      throw StateError('Account "$id" was not initialized');
    }
    final balance = account['balance_minor'];
    if (balance is! int) {
      throw StateError('Account "$id" has an invalid balance');
    }
    final accountNumber = account['account_number'];
    if (id == DatabaseConstants.accountChecking &&
        (accountNumber is! String ||
            !RegExp(r'^\d{12}$').hasMatch(accountNumber))) {
      throw StateError('The checking account number is invalid');
    }
    return HubAccountSummary(
      label: label,
      balanceMinor: balance,
      accountNumber: id == DatabaseConstants.accountChecking
          ? accountNumber as String
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final checkingAccount = _checkingAccount;
    if (checkingAccount == null) {
      return ColoredBox(
        color: AppColors.background,
        child: Center(
          child: _loading
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Impossible de charger les comptes.'),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _refresh,
                      child: const Text('Réessayer'),
                    ),
                  ],
                ),
        ),
      );
    }

    return MobilePageFrame(
      child: HubHomeScreen(
        checkingAccount: checkingAccount,
        otherAccounts: _otherAccounts,
        isRefreshing: _loading,
        error: _error,
        onRefresh: _refresh,
      ),
    );
  }
}
