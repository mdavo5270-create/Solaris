import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/mobile_page_frame.dart';
import 'data/profil_repository.dart';
import 'ui/profil_controller.dart';
import 'ui/screens/profil_home_screen.dart';
import 'ui/screens/settings_screen.dart';
import 'ui/screens/statistics_screen.dart';
import 'taxes/ui/tax_screen.dart';

class ProfilModule extends StatefulWidget {
  const ProfilModule({super.key, this.active = true, this.controller});

  final bool active;
  final ProfilController? controller;

  @override
  State<ProfilModule> createState() => _ProfilModuleState();
}

class _ProfilModuleState extends State<ProfilModule> {
  final GlobalKey<NavigatorState> _navigator = GlobalKey<NavigatorState>();
  ProfilController? _controller;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ProfilModule oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _controller?.setActive(false);
      if (oldWidget.controller == null) _controller?.dispose();
      _controller = null;
      _error = null;
      _load();
    } else {
      _controller?.setActive(widget.active);
      if (!oldWidget.active && widget.active) _refresh();
    }
  }

  Future<void> _load() async {
    ProfilController? controller;
    try {
      controller =
          widget.controller ?? ProfilController(store: ProfilRepository());
      controller.setActive(widget.active);
      await controller.refresh();
      if (!mounted) {
        if (widget.controller == null) {
          controller.dispose();
        } else {
          controller.setActive(false);
        }
        return;
      }
      setState(() {
        _controller = controller;
        _error = null;
      });
    } catch (error, stack) {
      if (widget.controller == null) controller?.dispose();
      if (!mounted) return;
      setState(() => _error = error);
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'Solaris Profil',
        ),
      );
    }
  }

  Future<void> _refresh() async {
    try {
      await _controller?.refresh();
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'Solaris Profil refresh',
        ),
      );
    }
  }

  @override
  void dispose() {
    if (widget.controller == null) {
      _controller?.dispose();
    } else {
      _controller?.setActive(false);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return ColoredBox(
        color: AppColors.background,
        child: Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Impossible de charger le profil.'),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () {
                        setState(() => _error = null);
                        _load();
                      },
                      child: const Text('Réessayer'),
                    ),
                  ],
                ),
        ),
      );
    }

    return MobilePageFrame(
      child: NavigatorPopHandler<Object?>(
        enabled: widget.active,
        onPopWithResult: (_) => _navigator.currentState?.maybePop(),
        child: Navigator(
          key: _navigator,
          onGenerateRoute: (settings) {
            if (settings.name == '/parametres') {
              return MaterialPageRoute<void>(
                settings: settings,
                builder: (_) => const SettingsScreen(),
              );
            }
            if (settings.name == '/statistiques') {
              return MaterialPageRoute<void>(
                settings: settings,
                builder: (_) => StatisticsScreen(controller: controller),
              );
            }
            if (settings.name == '/impots') {
              return MaterialPageRoute<void>(
                settings: settings,
                builder: (_) => const TaxScreen(),
              );
            }
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => ProfilHomeScreen(
                controller: controller,
                onOpenStatistics: () =>
                    _navigator.currentState?.pushNamed('/statistiques'),
                onOpenTaxes: () =>
                    _navigator.currentState?.pushNamed('/impots'),
                onOpenSettings: () =>
                    _navigator.currentState?.pushNamed('/parametres'),
              ),
            );
          },
        ),
      ),
    );
  }
}
