import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../application/count_controller.dart';
import '../../core/design/design.dart';
import '../format.dart';
import '../widgets/accelerator_selector.dart';
import '../widgets/common.dart';
import '../widgets/count_list.dart';
import '../widgets/detection_overlay.dart';
import '../widgets/metrics_overlay.dart';
import '../widgets/save_scan_sheet.dart';

/// Full-screen camera: live boxes over the preview, a big counter, and a
/// results sheet to freeze the count and save it to a shelf.
class CountScreen extends StatefulWidget {
  const CountScreen({super.key});

  @override
  State<CountScreen> createState() => _CountScreenState();
}

class _CountScreenState extends State<CountScreen> {
  late final CountController _c;
  final Stopwatch _opened = Stopwatch()..start();
  bool _showMetrics = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _c = CountController(AppScope.read(context));
    // start() may load AppState, which notifies: wait for the first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_c.start());
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _save(AppState state) async {
    final counts = Map.of(_c.counts);
    final accelerator = _c.engine?.active.label(isIOS: state.isIOS) ?? 'CPU';
    setState(() => _saving = true);
    final shelf = await showSaveScanSheet(
      context,
      shelves: state.scans.shelves,
      total: counts.values.fold(0, (a, b) => a + b),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (shelf == null) return;
    final scan = state.scans.add(
      shelf: shelf,
      counts: counts,
      scanDuration: _opened.elapsed,
      accelerator: accelerator,
      at: state.deps.clock(),
    );
    unawaited(
      Navigator.of(context)
          .pushReplacementNamed(Routes.scanDetail, arguments: scan),
    );
  }

  Future<void> _pickAccelerator(AppState state) => showModalBottomSheet<void>(
    context: context,
    builder: (sheet) => ListenableBuilder(
      listenable: state.settings,
      builder: (sheet, _) {
        final t = Theme.of(sheet).textTheme;
        final c = BrandColors.of(sheet);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Accelerator', style: t.headlineSmall),
                const SizedBox(height: Space.xxs),
                Text(
                  'Switch engines live: the camera keeps running.',
                  style: t.bodyMedium?.copyWith(color: c.inkSoft),
                ),
                const SizedBox(height: Space.md),
                AcceleratorSelector(
                  availability: state.availability,
                  selected: state.settings.accelerator,
                  isIOS: state.isIOS,
                  onChanged: (v) {
                    unawaited(_c.switchAccelerator(v));
                    Navigator.of(sheet).pop();
                  },
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Brand.backgroundDark,
        body: ListenableBuilder(
          listenable: Listenable.merge([_c, state.settings]),
          builder: (context, _) => LayoutBuilder(
            builder: (context, box) {
              final bottomInset = MediaQuery.paddingOf(context).bottom;
              final collapsed = 236 + bottomInset;
              final minFrac = (collapsed / box.maxHeight).clamp(0.15, 0.6);
              return Stack(
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Brand.tealDark.withValues(alpha: 0.55),
                            Brand.backgroundDark,
                          ],
                          stops: const [0, 0.45],
                        ),
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SafeArea(bottom: false, child: _topBar(context, state)),
                      _counter(context),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            Space.md,
                            Space.xs,
                            Space.md,
                            Space.md,
                          ),
                          child: _viewfinder(context, state),
                        ),
                      ),
                      SizedBox(height: collapsed - Radii.xl),
                    ],
                  ),
                  DraggableScrollableSheet(
                    initialChildSize: minFrac,
                    minChildSize: minFrac,
                    maxChildSize: math.max(0.72, minFrac),
                    snap: true,
                    builder: (context, scroll) =>
                        _sheet(context, state, scroll),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context, AppState state) {
    final engine = _c.engine;
    final kind = engine?.active ?? kindOfChoice(state.settings.accelerator);
    final label = engine == null
        ? state.settings.accelerator.label
        : engineLabel(engine, isIOS: state.isIOS);
    final dot = kind == null
        ? Brand.yellow
        : acceleratorColor(kind.index, Brightness.dark);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.md, Space.xs, Space.md, 0),
      child: Row(
        children: [
          GlassPill(
            key: const ValueKey('count-close'),
            tooltip: 'Close',
            padding: const EdgeInsets.all(10),
            onTap: () => Navigator.of(context).maybePop(),
            child: const Icon(Icons.close_rounded),
          ),
          const SizedBox(width: Space.xs),
          Expanded(
            child: Center(
              child: GlassPill(
                key: const ValueKey('count-accelerator'),
                tooltip: 'Switch accelerator',
                onTap: _c.status == SessionStatus.starting
                    ? null
                    : () => _pickAccelerator(state),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedContainer(
                      duration: Motion.normal,
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: dot,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: dot.withValues(alpha: 0.6),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: Space.xs),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(Icons.expand_more_rounded, size: 18),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: Space.xs),
          GlassPill(
            key: const ValueKey('count-metrics'),
            tooltip: _showMetrics ? 'Hide metrics' : 'Show metrics',
            padding: const EdgeInsets.all(10),
            onTap: () => setState(() => _showMetrics = !_showMetrics),
            child: Icon(
              _showMetrics ? Icons.insights_rounded : Icons.insights_outlined,
              color: _showMetrics ? Brand.yellow : Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _counter(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final frozen = _c.isFrozen;
    return Padding(
      padding: const EdgeInsets.only(top: Space.sm),
      child: Column(
        children: [
          AnimatedCount(
            _c.total,
            style: t.displayMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.5,
              height: 1,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: Space.xxs),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: Motion.normal,
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: frozen
                      ? Brand.yellow
                      : (_c.status == SessionStatus.running
                            ? Brand.success
                            : Brand.inkFaint),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                frozen ? 'items on shelf · frozen' : 'items on shelf',
                style: t.bodyMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.78),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _viewfinder(BuildContext context, AppState state) {
    final source = _c.source;
    final t = Theme.of(context).textTheme;
    if (source == null) {
      final failed = _c.status == SessionStatus.error;
      return DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: Radii.all(Radii.xl),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(Space.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (failed)
                  const Icon(
                    Icons.no_photography_outlined,
                    color: Colors.white,
                    size: 40,
                  )
                else
                  const SizedBox.square(
                    dimension: 36,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: Brand.yellow,
                    ),
                  ),
                const SizedBox(height: Space.md),
                Text(
                  failed ? 'Could not start the camera' : 'Starting camera…',
                  style: t.titleMedium?.copyWith(color: Colors.white),
                  textAlign: TextAlign.center,
                ),
                if (failed && _c.error != null) ...[
                  const SizedBox(height: Space.xs),
                  Text(
                    _c.error!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: t.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: Space.md),
                  FilledButton.tonalIcon(
                    key: const ValueKey('count-retry'),
                    onPressed: () => unawaited(_c.start()),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Try again'),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }
    final note = state.isDemo
        ? 'Simulated engine · sample shelf'
        : (_c.sourceNote != null ? 'Still test frames' : null);
    return Center(
      child: AnimatedContainer(
        duration: Motion.normal,
        decoration: BoxDecoration(
          borderRadius: Radii.all(Radii.xl + 3),
          border: Border.all(
            color: _c.isFrozen
                ? Brand.yellow
                : Colors.white.withValues(alpha: 0.12),
            width: 3,
          ),
        ),
        child: ClipRRect(
          borderRadius: Radii.all(Radii.xl),
          child: Stack(
            children: [
              source.buildPreview(context),
              Positioned.fill(
                child: DetectionOverlay(detections: _c.detections),
              ),
              if (_c.status == SessionStatus.starting)
                Positioned.fill(
                  child: ColoredBox(
                    color: Brand.ink.withValues(alpha: 0.35),
                    child: const Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: Brand.yellow,
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: Space.sm,
                top: Space.sm,
                child: AnimatedSwitcher(
                  duration: Motion.normal,
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: ScaleTransition(
                      scale: Tween(begin: 0.92, end: 1.0).animate(a),
                      alignment: Alignment.topLeft,
                      child: child,
                    ),
                  ),
                  child: _showMetrics
                      ? MetricsOverlay(
                          key: const ValueKey('metrics-on'),
                          metrics: _c.metrics,
                          engine: _c.engine,
                          thermal: _c.thermal,
                          isDemo: state.isDemo,
                          isIOS: state.isIOS,
                        )
                      : const SizedBox.shrink(),
                ),
              ),
              if (note != null)
                Positioned(
                  left: Space.sm,
                  bottom: Space.sm,
                  right: Space.sm,
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: GlassPill(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.science_outlined,
                            size: 15,
                            color: Brand.yellow,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              note,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.labelSmall?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sheet(BuildContext context, AppState state, ScrollController scroll) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final frozen = _c.isFrozen;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(Radii.xl),
        ),
        boxShadow: Shadows.lifted,
      ),
      child: ListView(
        controller: scroll,
        padding: EdgeInsets.fromLTRB(
          Space.lg,
          0,
          Space.lg,
          Space.lg + bottomInset,
        ),
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: c.line,
                borderRadius: Radii.all(Radii.pill),
              ),
            ),
          ),
          Row(
            children: [
              Flexible(
                child: Text(
                  'Results',
                  style: t.titleLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: Space.xs),
              AnimatedSwitcher(
                duration: Motion.fast,
                child: frozen
                    ? Tag(
                        'FROZEN',
                        key: const ValueKey('tag-frozen'),
                        color: c.accent,
                        filled: true,
                        icon: Icons.pause_rounded,
                      )
                    : Tag(
                        'LIVE',
                        key: const ValueKey('tag-live'),
                        color: c.success,
                        icon: Icons.circle,
                      ),
              ),
              const Spacer(),
              AnimatedCount(
                _c.total,
                suffix: ' items',
                style: t.titleSmall?.copyWith(color: c.inkSoft),
              ),
            ],
          ),
          const SizedBox(height: Space.sm),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  key: const ValueKey('count-freeze'),
                  onPressed: _c.toggleFreeze,
                  icon: Icon(
                    frozen ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  ),
                  label: Text(
                    frozen ? 'Resume' : 'Freeze',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.fade,
                  ),
                ),
              ),
              const SizedBox(width: Space.sm),
              Expanded(
                flex: 2,
                child: PrimaryButton(
                  key: const ValueKey('count-save'),
                  label: 'Save scan',
                  icon: Icons.bookmark_add_rounded,
                  onPressed: _c.total == 0 || _saving
                      ? null
                      : () => unawaited(_save(state)),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.md),
          CountList(counts: _c.counts, frozen: frozen, showHeader: false),
          if (_c.sourceNote case final note?) ...[
            const SizedBox(height: Space.md),
            NoticeBanner(text: note, icon: Icons.photo_outlined),
          ],
          if (_c.error case final err?
              when _c.status != SessionStatus.error) ...[
            const SizedBox(height: Space.sm),
            NoticeBanner(
              text: err,
              icon: Icons.error_outline_rounded,
              error: true,
            ),
          ],
          if (_c.fallbacks.isNotEmpty) ...[
            const SizedBox(height: Space.md),
            Text('Accelerator fallbacks', style: t.labelLarge),
            for (final f in _c.fallbacks)
              Padding(
                padding: const EdgeInsets.only(top: Space.xxs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.subdirectory_arrow_right_rounded,
                        size: 15,
                        color: c.inkSoft,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Skipped ${f.accelerator.label(isIOS: state.isIOS)}: ${f.reason}',
                        style: t.bodySmall?.copyWith(color: c.inkSoft),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
