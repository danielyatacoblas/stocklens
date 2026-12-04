import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../application/benchmark_controller.dart';
import '../../application/benchmark_runner.dart';
import '../../core/design/design.dart';
import '../../domain/accelerator.dart';
import '../../domain/entities/benchmark_run.dart';
import '../format.dart';
import '../widgets/accelerator_selector.dart';
import '../widgets/common.dart';
import '../widgets/line_chart.dart';

/// "Pro" tab: runs the same input through CPU, GPU and NPU and compares
/// latency, FPS and heat. Lives inside the tab shell (no back button).
class BenchmarkScreen extends StatefulWidget {
  const BenchmarkScreen({super.key});

  @override
  State<BenchmarkScreen> createState() => _BenchmarkScreenState();
}

class _BenchmarkScreenState extends State<BenchmarkScreen> {
  late final BenchmarkController _c;

  @override
  void initState() {
    super.initState();
    _c = BenchmarkController(AppScope.read(context));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      body: ListenableBuilder(
        listenable: Listenable.merge([_c, state.settings]),
        builder: (context, _) {
          final session = state.lastSession;
          return SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: Space.xxl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(context, state),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.md,
                    Space.lg,
                    Space.md,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (state.isDemo) ...[
                        const NoticeBanner(
                          icon: Icons.science_outlined,
                          text: 'Simulated engine: latencies are not real measurements.',
                        ),
                        const SizedBox(height: Space.md),
                      ],
                      _setup(context, state),
                      const SizedBox(height: Space.md),
                      _action(context, state),
                      if (_c.error case final err?) ...[
                        const SizedBox(height: Space.sm),
                        NoticeBanner(
                          text: err,
                          icon: Icons.error_outline_rounded,
                          error: true,
                        ),
                      ],
                      AnimatedSize(
                        duration: Motion.normal,
                        curve: Motion.curve,
                        alignment: Alignment.topCenter,
                        child: _c.isRunning && _c.progress != null
                            ? Padding(
                                padding: const EdgeInsets.only(top: Space.md),
                                child: _liveCard(
                                  context,
                                  _c.progress!,
                                  state.isIOS,
                                ),
                              )
                            : const SizedBox(width: double.infinity),
                      ),
                      if (_c.isRunning || _c.latency.isNotEmpty) ...[
                        const SizedBox(height: Space.md),
                        SectionCard(
                          title: 'Latency per frame',
                          icon: Icons.show_chart_rounded,
                          child: LineChart(
                            series: _c.latency,
                            unit: 'ms',
                            isIOS: state.isIOS,
                          ),
                        ),
                      ],
                      const SizedBox(height: Space.xl),
                      if (session != null)
                        ..._results(context, state, session)
                      else if (!_c.isRunning)
                        _methodology(context, state),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _header(BuildContext context, AppState state) {
    final c = BrandColors.of(context);
    final t = Theme.of(context).textTheme;
    final d = state.device;
    final running = _c.isRunning;
    final unavailable = [
      for (final k in AcceleratorKind.values)
        if (state.availability[k] case final a? when !a.isAvailable) a,
    ];
    return BrandHeader(
      eyebrow: 'Pro · on-device',
      title: 'Benchmark',
      subtitle: d == null
          ? 'Reading device…'
          : '${d.displayName.isEmpty ? d.model : d.displayName} · ${d.soc.isEmpty ? 'SoC unknown' : d.soc}',
      trailing: state.isDemo
          ? Tag('SIMULATED', color: c.accent, filled: true)
          : null,
      bottom: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Accelerators to compare',
            style: t.labelMedium?.copyWith(
              color: c.headerInk.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: Space.xs),
          Wrap(
            spacing: Space.xs,
            runSpacing: Space.xs,
            children: [
              for (final k in AcceleratorKind.values) _chip(state, k, running),
            ],
          ),
          for (final a in unavailable)
            Padding(
              padding: const EdgeInsets.only(top: Space.xs),
              child: Text(
                '${a.kind.label(isIOS: state.isIOS)} unavailable: ${a.reason}',
                style: t.bodySmall?.copyWith(
                  color: c.headerInk.withValues(alpha: 0.8),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _chip(AppState state, AcceleratorKind k, bool running) {
    final a = state.availability[k];
    final available = a?.isAvailable ?? k == AcceleratorKind.cpu;
    final chip = PillChip(
      key: ValueKey('bench-${k.name}'),
      label: k.label(isIOS: state.isIOS),
      icon: acceleratorIcon(k),
      onHeader: true,
      selected: _c.selected.contains(k),
      enabled: !running && available,
      onTap: () => _c.toggle(k),
    );
    return a?.reason == null ? chip : Tooltip(message: a!.reason, child: chip);
  }

  Widget _setup(BuildContext context, AppState state) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final running = _c.isRunning;
    return SectionCard(
      title: 'Setup',
      icon: Icons.tune_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Duration per accelerator', style: t.labelLarge),
          const SizedBox(height: Space.xs),
          DurationSelector(settings: state.settings, enabled: !running),
          const SizedBox(height: Space.md),
          Text('Input', style: t.labelLarge),
          const SizedBox(height: Space.xs),
          Wrap(
            spacing: Space.xs,
            runSpacing: Space.xs,
            children: [
              PillChip(
                key: const ValueKey('bench-input-still'),
                label: 'Sample shelf',
                icon: Icons.image_outlined,
                selected: !_c.useCamera,
                enabled: !running,
                onTap: () => _c.useCamera = false,
              ),
              PillChip(
                key: const ValueKey('bench-input-camera'),
                label: 'Fixed camera',
                icon: Icons.videocam_outlined,
                selected: _c.useCamera,
                enabled: !running,
                onTap: () => _c.useCamera = true,
              ),
            ],
          ),
          const SizedBox(height: Space.xs),
          Text(
            _c.useCamera
                ? 'Latest camera frame each time. Put the phone on a stand.'
                : 'The same synthetic shelf frame, every time: the fairest input.',
            style: t.bodySmall?.copyWith(color: c.inkSoft),
          ),
          const SizedBox(height: Space.sm),
          Text(
            'Warmup ${_c.warmup.inSeconds} s discarded, then '
            '${state.settings.benchmarkDuration.inSeconds} s measured per accelerator; '
            'cooldown between runs.',
            style: t.bodySmall?.copyWith(color: c.inkSoft),
          ),
        ],
      ),
    );
  }

  Widget _action(BuildContext context, AppState state) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final n = _c.selected.length;
    final perRun = _c.warmup + state.settings.benchmarkDuration;
    final estimate = Duration(seconds: perRun.inSeconds * n);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSwitcher(
          duration: Motion.fast,
          child: _c.isRunning
              ? SizedBox(
                  key: const ValueKey('cancel'),
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: const ValueKey('bench-cancel'),
                    onPressed: _c.cancel,
                    icon: const Icon(Icons.stop_rounded),
                    label: const Text('Cancel'),
                  ),
                )
              : PrimaryButton(
                  key: const ValueKey('bench-start'),
                  label: 'Start benchmark',
                  icon: Icons.play_arrow_rounded,
                  onPressed: n == 0 ? null : () => unawaited(_c.start()),
                ),
        ),
        const SizedBox(height: Space.xs),
        Text(
          n == 0
              ? 'Pick at least one accelerator.'
              : '$n accelerator${n == 1 ? '' : 's'} · about ${humanDuration(estimate)} plus cooldowns',
          textAlign: TextAlign.center,
          style: t.bodySmall?.copyWith(color: c.inkSoft),
        ),
      ],
    );
  }

  Widget _liveCard(BuildContext context, BenchmarkProgress p, bool isIOS) {
    final theme = Theme.of(context);
    final t = theme.textTheme;
    final c = BrandColors.of(context);
    final k = p.accelerator;
    final color = k == null
        ? theme.colorScheme.primary
        : acceleratorColor(k.index, theme.brightness);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBadge(acceleratorIcon(k), color: color),
              const SizedBox(width: Space.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(phaseLabel(p.phase.name), style: t.titleSmall),
                    Text(
                      '${k?.label(isIOS: isIOS) ?? '—'} · '
                      'accelerator ${(p.index + 1).clamp(1, p.total)} of ${p.total}',
                      style: t.bodySmall?.copyWith(color: c.inkSoft),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: p.lastLatencyMs ?? 0),
                    duration: Motion.normal,
                    curve: Motion.curve,
                    builder: (context, v, _) => Text(
                      p.lastLatencyMs == null ? '—' : fmtMs(v),
                      style: t.headlineSmall?.copyWith(
                        color: color,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Text(
                    'ms last frame',
                    style: t.labelSmall?.copyWith(color: c.inkSoft),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: Space.md),
          FillBar(value: p.phaseFraction, color: color),
          const SizedBox(height: Space.xs),
          Text(
            [
              '${p.phaseElapsed.inSeconds} / ${p.phaseLength.inSeconds} s',
              if (p.thermal?.batteryTempC case final temp?)
                '${temp.toStringAsFixed(1)} °C',
              if (p.thermal?.level case final l?) 'thermal ${l.label}',
            ].join(' · '),
            style: t.bodySmall?.copyWith(color: c.inkSoft),
          ),
        ],
      ),
    );
  }

  List<Widget> _results(
    BuildContext context,
    AppState state,
    BenchmarkSession s,
  ) {
    final theme = Theme.of(context);
    final t = theme.textTheme;
    final c = BrandColors.of(context);
    final ok = s.runs.where((r) => !r.failed && r.frames > 0).toList();
    final bars = [
      for (final r in ok)
        BarDatum(
          label: (r.engine?.active ?? r.requested).label(isIOS: state.isIOS),
          value: r.total.p50Ms,
          high: r.total.p95Ms,
          color: acceleratorColor(
            (r.engine?.active ?? r.requested).index,
            theme.brightness,
          ),
          caption: '${r.fps.toStringAsFixed(0)} FPS',
        ),
    ];
    final thermal = _c.temperature.isNotEmpty
        ? _c.temperature
        : {
            for (final r in s.runs)
              if (r.thermal.any((x) => x.batteryTempC != null))
                (r.engine?.active ?? r.requested): [
                  for (final x in r.thermal)
                    if (x.batteryTempC case final temp?)
                      SeriesPoint(x.elapsed.inMilliseconds / 1000, temp),
                ],
          };
    return [
      Row(
        children: [
          Expanded(child: Text('Last session', style: t.titleLarge)),
          TextButton.icon(
            key: const ValueKey('bench-results'),
            onPressed: _c.isRunning
                ? null
                : () => Navigator.of(context).pushNamed(Routes.results),
            icon: const Icon(Icons.table_chart_outlined, size: 18),
            label: const Text('Full results'),
          ),
        ],
      ),
      Text(
        '${s.modelName} · ${s.inputName} · ${s.duration.inSeconds} s per accelerator',
        style: t.bodySmall?.copyWith(color: c.inkSoft),
      ),
      const SizedBox(height: Space.sm),
      SectionCard(
        title: 'Latency p50',
        icon: Icons.speed_rounded,
        trailing: Text(
          'lower is better',
          style: t.labelSmall?.copyWith(color: c.inkSoft),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: Space.xs),
            if (bars.isEmpty)
              Text('Every run failed: see Full results.', style: t.bodyMedium)
            else
              AcceleratorBarChart(bars: bars),
            const SizedBox(height: Space.sm),
            Text(
              'Bar = median end-to-end latency per frame. Whisker = p95.',
              style: t.bodySmall?.copyWith(color: c.inkSoft),
            ),
          ],
        ),
      ),
      const SizedBox(height: Space.md),
      SectionCard(
        title: 'Battery temperature',
        icon: Icons.thermostat_rounded,
        child: LineChart(
          series: thermal,
          unit: '°C',
          isIOS: state.isIOS,
          emptyText: 'No battery temperature on this device',
        ),
      ),
    ];
  }

  Widget _methodology(BuildContext context, AppState state) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final steps = [
      (
        Icons.local_fire_department_outlined,
        'Warmup',
        '${_c.warmup.inSeconds} s per accelerator, discarded: caches and clocks settle.',
      ),
      (
        Icons.timer_outlined,
        'Measure',
        '${state.settings.benchmarkDuration.inSeconds} s on the same input, frames back to back.',
      ),
      (
        Icons.ac_unit_rounded,
        'Cool down',
        'Waits for the starting thermal state before the next run.',
      ),
      (
        Icons.sync_alt_rounded,
        'Rotate',
        'The order changes every session, so no one always runs cold.',
      ),
    ];
    return AppCard(
      padding: const EdgeInsets.all(Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(Icons.insights_rounded, color: c.warning, size: 44),
              const SizedBox(width: Space.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('No session yet', style: t.titleMedium),
                    Text(
                      'Run one to compare p50/p95 latency, FPS and heat.',
                      style: t.bodySmall?.copyWith(color: c.inkSoft),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.md),
          for (final (i, (icon, title, body)) in steps.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary
                          .withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: t.labelMedium?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: Space.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(icon, size: 16, color: c.inkSoft),
                            const SizedBox(width: 6),
                            Text(title, style: t.titleSmall),
                          ],
                        ),
                        Text(
                          body,
                          style: t.bodySmall?.copyWith(color: c.inkSoft),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
