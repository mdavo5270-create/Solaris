import 'package:flutter/material.dart';

import '../data/holding_repository.dart';
import 'holding_controller.dart';
import 'screens/holding_fusions_screen.dart';
import 'screens/holding_home_screen.dart';
import 'screens/holding_infos_screen.dart';
import 'screens/holding_rename_screen.dart';
import 'screens/holding_stage_screen.dart';

class HoldingModule extends StatefulWidget {
  const HoldingModule({super.key, this.repository});

  final HoldingRepository? repository;

  @override
  State<HoldingModule> createState() => _HoldingModuleState();
}

class _HoldingModuleState extends State<HoldingModule> {
  late final HoldingController _controller = HoldingController(
    repository: widget.repository ?? HoldingRepository(),
  );
  final GlobalKey<NavigatorState> _navigator = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await _controller.refresh();
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      if (_controller.snapshot == null) {
        return Scaffold(
          backgroundColor: const Color(0xFF0C0C0F),
          body: SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    tooltip: 'Retour',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: _controller.error == null
                        ? const CircularProgressIndicator()
                        : FilledButton(
                            onPressed: _load,
                            child: const Text('Réessayer'),
                          ),
                  ),
                ),
              ],
            ),
          ),
        );
      }
      return NavigatorPopHandler<Object?>(
        onPopWithResult: (_) => _navigator.currentState?.maybePop(),
        child: Navigator(
          key: _navigator,
          onGenerateRoute: (settings) => MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => HoldingFusionsScreen(
              controller: _controller,
              onOpenHolding: _openHolding,
              onExit: () => Navigator.of(context).maybePop(),
            ),
          ),
        ),
      );
    },
  );

  void _openHolding() {
    _navigator.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => HoldingHomeScreen(
          controller: _controller,
          onOpenStage: _openStage,
          onOpenInfos: _openInfos,
        ),
      ),
    );
  }

  void _openStage(int stage) {
    _navigator.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => HoldingStageScreen(
          controller: _controller,
          previewStage: stage,
          onOpenStage: _openStage,
          onOpenInfos: _openInfos,
        ),
      ),
    );
  }

  void _openInfos() {
    _navigator.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => HoldingInfosScreen(
          controller: _controller,
          onOpenRename: () {
            _navigator.currentState?.push(
              MaterialPageRoute<void>(
                builder: (_) => HoldingRenameScreen(controller: _controller),
              ),
            );
          },
        ),
      ),
    );
  }
}
