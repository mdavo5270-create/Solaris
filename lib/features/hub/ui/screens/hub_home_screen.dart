import 'package:flutter/material.dart';

import '../../../../core/format/money_format.dart';
import '../../../../core/theme/app_theme.dart';

@immutable
class HubAccountSummary {
  const HubAccountSummary({
    required this.label,
    required this.balanceMinor,
    this.accountNumber,
  });

  final String label;
  final int balanceMinor;
  final String? accountNumber;
}

class HubHomeScreen extends StatelessWidget {
  const HubHomeScreen({
    super.key,
    required this.checkingAccount,
    required this.otherAccounts,
    this.isRefreshing = false,
    this.error,
    this.onRefresh,
  });

  final HubAccountSummary checkingAccount;
  final List<HubAccountSummary> otherAccounts;
  final bool isRefreshing;
  final Object? error;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(title: const Text('Hub')),
    body: RefreshIndicator(
      onRefresh: () async => onRefresh?.call(),
      color: AppColors.gold,
      backgroundColor: AppColors.surface,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          Text(
            'Votre centre financier',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          _CheckingAccountCard(account: checkingAccount),
          const SizedBox(height: 14),
          _PrimaryAccountNotice(),
          const SizedBox(height: 26),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Autres comptes',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (isRefreshing)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.gold,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          for (final account in otherAccounts) ...[
            _OtherAccountRow(account: account),
            const SizedBox(height: 8),
          ],
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(
              'Actualisation impossible. Tirez vers le bas pour réessayer.',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.negative),
            ),
          ],
        ],
      ),
    ),
  );
}

class _CheckingAccountCard extends StatelessWidget {
  const _CheckingAccountCard({required this.account});

  final HubAccountSummary account;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.elevated, AppColors.surface],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.gold.withValues(alpha: 0.07),
            blurRadius: 24,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.account_balance_rounded,
                  color: AppColors.gold,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Compte courant',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Icon(Icons.contactless_rounded, color: AppColors.gold),
            ],
          ),
          const SizedBox(height: 26),
          const Text(
            'SOLDE DISPONIBLE',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 11,
              letterSpacing: 1.3,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            formatLira(account.balanceMinor),
            style: const TextStyle(
              color: AppColors.gold,
              fontSize: 29,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'NUMÉRO DE COMPTE',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 10,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            _groupAccountNumber(account.accountNumber!),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              letterSpacing: 1.8,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  String _groupAccountNumber(String value) => [
    for (var index = 0; index < value.length; index += 4)
      value.substring(
        index,
        index + 4 > value.length ? value.length : index + 4,
      ),
  ].join(' ');
}

class _PrimaryAccountNotice extends StatelessWidget {
  const _PrimaryAccountNotice();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: AppColors.gold.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.gold.withValues(alpha: 0.2)),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, color: AppColors.gold, size: 20),
        SizedBox(width: 11),
        Expanded(
          child: Text(
            'Votre compte principal finance les achats Patrimoine et les dépôts vers vos comptes d’investissement.',
            style: TextStyle(color: Colors.white, fontSize: 13, height: 1.45),
          ),
        ),
      ],
    ),
  );
}

class _OtherAccountRow extends StatelessWidget {
  const _OtherAccountRow({required this.account});

  final HubAccountSummary account;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.outline),
    ),
    child: Row(
      children: [
        const Icon(
          Icons.account_balance_wallet_outlined,
          color: AppColors.muted,
          size: 20,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            account.label,
            style: const TextStyle(color: Colors.white, fontSize: 14),
          ),
        ),
        Text(
          formatLira(account.balanceMinor),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}
