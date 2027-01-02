import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/models/construction_models.dart';
import '../construction_controller.dart';
import '../construction_format.dart';
import '../widgets/construction_widgets.dart';

class ConstructionProjectsScreen extends StatefulWidget {
  const ConstructionProjectsScreen({super.key, required this.controller});

  final ConstructionController controller;

  @override
  State<ConstructionProjectsScreen> createState() =>
      _ConstructionProjectsScreenState();
}

class _ConstructionProjectsScreenState extends State<ConstructionProjectsScreen>
    with WidgetsBindingObserver {
  int _nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshNow();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _refreshNow());
  }

  void _refreshNow() {
    if (!mounted) return;
    _nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshNow();
      _timer ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) => _refreshNow(),
      );
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final snapshot = widget.controller.snapshot!;
      final jobs = snapshot.jobsInProgress;
      return ConstructionScaffold(
        title: 'Liste des projets',
        children: [
          Text(
            '${jobs.length} ${jobs.length == 1 ? 'projet actif' : 'projets actifs'}',
            style: const TextStyle(color: ConstructionColors.muted),
          ),
          const SizedBox(height: 16),
          if (jobs.isEmpty)
            ConstructionPanel(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  const Icon(
                    Icons.apartment_outlined,
                    size: 42,
                    color: ConstructionColors.gold,
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Vous n’avez aucun projet actif',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Refaites le plein de ressources et commencez à construire un nouveau bien.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: ConstructionColors.muted),
                  ),
                  const SizedBox(height: 18),
                  ConstructionSecondaryButton(
                    label: 'Réapprovisionner les ressources',
                    icon: Icons.inventory_2_outlined,
                    onPressed: () =>
                        Navigator.of(context).pushNamed('/resources'),
                  ),
                ],
              ),
            )
          else
            for (final job in jobs) ...[
              ConstructionPanel(
                padding: const EdgeInsets.all(14),
                child: _JobProjectCard(job: job, nowMs: _nowMs),
              ),
              const SizedBox(height: 12),
            ],
        ],
      );
    },
  );
}

class _JobProjectCard extends StatelessWidget {
  const _JobProjectCard({required this.job, required this.nowMs});

  final ConstructionJob job;
  final int nowMs;

  @override
  Widget build(BuildContext context) {
    final started = nowMs >= job.startedAtMs;
    final remaining = started
        ? (job.endsAtMs - nowMs).clamp(0, job.endsAtMs)
        : 0;
    final hours = remaining ~/ Duration.millisecondsPerHour;
    final minutes =
        remaining %
        Duration.millisecondsPerHour ~/
        Duration.millisecondsPerMinute;
    final isReady = started && nowMs >= job.endsAtMs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          height: 130,
          decoration: BoxDecoration(
            color: const Color(0xFF212630),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(
            Icons.apartment_rounded,
            size: 58,
            color: ConstructionColors.gold,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          job.building.name,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Icon(
              isReady ? Icons.check_circle_outline : Icons.timer_outlined,
              size: 16,
              color: isReady
                  ? ConstructionColors.green
                  : ConstructionColors.gold,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                !started
                    ? 'Horloge incohérente : début ${job.startedAtMs} ms UTC'
                    : isReady
                    ? 'Prêt à vendre'
                    : '⏱ $hours h $minutes min',
                style: const TextStyle(color: ConstructionColors.muted),
              ),
            ),
            Text(
              formatConstructionLira(job.saleMinor),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ],
    );
  }
}
