import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/database/daos/debug_account_credit_dao.dart';
import '../widgets/profil_widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const appVersion = '1.0.0';

  void _showUnavailable(BuildContext context) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Bientôt disponible')));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ProfilPalette.background,
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 28, 18, 24),
        children: [
          ProfilPageHeader(
            title: 'Paramètres',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          const ProfilSectionTitle('Sauvegarde'),
          const Padding(
            padding: EdgeInsets.only(bottom: 2),
            child: Text(
              'Retrouvez votre progression sur tous vos appareils.',
              style: TextStyle(color: ProfilPalette.muted),
            ),
          ),
          for (final provider in ['Google', 'Apple', 'Facebook'])
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _LoginRow(
                provider: provider,
                onPressed: () => _showUnavailable(context),
              ),
            ),
          const ProfilSectionTitle('Aide et support'),
          _ActionButton(
            label: 'Écrire au support',
            background: ProfilPalette.gold,
            foreground: ProfilPalette.card,
            onPressed: () => _showUnavailable(context),
          ),
          const ProfilSectionTitle('Autres options'),
          if (kDebugMode) ...[
            const SizedBox(height: 8),
            const _DebugCreditAccounts(),
          ],
          _ActionButton(
            label: 'Évaluer l’application',
            background: ProfilPalette.button,
            foreground: Colors.white,
            onPressed: () => _showUnavailable(context),
          ),
          const SizedBox(height: 8),
          const _ActionButton(
            label: 'Réinitialiser la progression',
            background: ProfilPalette.button,
            foreground: ProfilPalette.danger,
            onPressed: null,
          ),
          const SizedBox(height: 8),
          _ActionButton(
            label: 'Supprimer le compte',
            background: ProfilPalette.button,
            foreground: ProfilPalette.danger,
            onPressed: () => _showUnavailable(context),
          ),
          const SizedBox(height: 20),
          const Center(
            child: Text(
              'Version $appVersion',
              style: TextStyle(color: ProfilPalette.muted),
            ),
          ),
        ],
      ),
    ),
  );
}

class _DebugCreditAccounts extends StatefulWidget {
  const _DebugCreditAccounts();

  @override
  State<_DebugCreditAccounts> createState() => _DebugCreditAccountsState();
}

class _DebugCreditAccountsState extends State<_DebugCreditAccounts> {
  final _dao = DebugAccountCreditDao();
  bool _busy = false;

  Future<void> _credit() async {
    if (_busy || !kDebugMode) return;
    setState(() => _busy = true);
    try {
      await _dao.creditAllAccountsToDebugCap();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Les cinq comptes sont prêts pour le test.'),
        ),
      );
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'Solaris debug account credit',
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Crédit de test impossible : $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _ActionButton(
    label: _busy
        ? 'Crédit des comptes en cours…'
        : 'Mode test : créditer tous les comptes',
    background: ProfilPalette.button,
    foreground: ProfilPalette.gold,
    onPressed: _busy || !kDebugMode ? null : _credit,
  );
}

class _LoginRow extends StatelessWidget {
  const _LoginRow({required this.provider, required this.onPressed});

  final String provider;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: ProfilPalette.card,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            provider,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF3A2F12),
            foregroundColor: ProfilPalette.gold,
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: const Text('Se connecter'),
        ),
      ],
    ),
  );
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.background,
    required this.foreground,
    required this.onPressed,
  });

  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 50,
    width: double.infinity,
    child: FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        disabledBackgroundColor: background,
        disabledForegroundColor: foreground,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
      ),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
    ),
  );
}
