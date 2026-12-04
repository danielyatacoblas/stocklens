import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/design/design.dart';
import '../../domain/entities/benchmark_run.dart';
import '../format.dart';
import '../widgets/common.dart';
import '../widgets/results_table.dart';

class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  bool _exporting = false;
  List<String> _paths = const [];
  String? _exportError;

  Future<void> _export(AppState state, BenchmarkSession s) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _exporting = true;
      _exportError = null;
    });
    try {
      final files = await state.deps.writer.write(s);
      _paths = [for (final f in files) f.path];
      messenger.showSnackBar(
        SnackBar(content: Text('Saved ${files.length} files (JSON + CSV)')),
      );
    } catch (e) {
      _exportError = 'Export failed: $e';
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final s = state.lastSession;
    final c = BrandColors.of(context);
    final t = Theme.of(context).textTheme;
    final canPop = Navigator.of(context).canPop();
    final header = BrandHeader(
      leading: canPop ? BackButton(color: c.headerInk) : null,
      eyebrow: 'Benchmark',
      title: 'Results',
      subtitle: s == null
          ? null
          : (s.device.displayName.isEmpty
                ? s.device.model
                : s.device.displayName),
    );
    return Scaffold(
      body: s == null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(Space.xl),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconBadge(
                            Icons.table_chart_outlined,
                            size: 56,
                            color: c.inkSoft,
                          ),
                          const SizedBox(height: Space.md),
                          Text(
                            'No results yet. Run a benchmark first.',
                            textAlign: TextAlign.center,
                            style: t.bodyLarge?.copyWith(color: c.inkSoft),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: Space.xxl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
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
                        _info(context, s),
                        const SizedBox(height: Space.lg),
                        SectionHeader('Per accelerator'),
                        ResultsTable(session: s, isIOS: state.isIOS),
                        const SizedBox(height: Space.lg),
                        SectionCard(
                          title: 'Methodology',
                          icon: Icons.science_outlined,
                          child: Text(
                            'Warmup ${s.warmup.inSeconds} s discarded, then ${s.duration.inSeconds} s measured '
                            'per accelerator on the same input. Between runs the phone cools down to its '
                            'initial thermal state (bounded wait). The accelerator order is rotated '
                            'between sessions. p50/p95 are end-to-end per frame (conversion + inference + '
                            'postprocess). Parity = output deviation vs a CPU reference. Battery % is '
                            'measured manually (10 min, same brightness, unplugged).',
                            style: t.bodySmall?.copyWith(
                              color: c.inkSoft,
                              height: 1.45,
                            ),
                          ),
                        ),
                        const SizedBox(height: Space.lg),
                        PrimaryButton(
                          key: const ValueKey('results-export'),
                          onPressed: _exporting
                              ? null
                              : () => _export(state, s),
                          icon: Icons.ios_share_rounded,
                          label: _exporting
                              ? 'Exporting…'
                              : 'Export JSON + CSV',
                        ),
                        const SizedBox(height: Space.xs),
                        Text(
                          'Files stay on this phone. Share them yourself if you want to.',
                          textAlign: TextAlign.center,
                          style: t.bodySmall?.copyWith(color: c.inkSoft),
                        ),
                        if (_paths.isNotEmpty) ...[
                          const SizedBox(height: Space.md),
                          AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.check_circle_rounded,
                                      color: c.success,
                                      size: 20,
                                    ),
                                    const SizedBox(width: Space.xs),
                                    Text('Saved', style: t.titleSmall),
                                  ],
                                ),
                                for (final p in _paths)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: Space.xs,
                                    ),
                                    child: SelectableText(
                                      p,
                                      style: t.bodySmall,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                        if (_exportError case final err?) ...[
                          const SizedBox(height: Space.sm),
                          NoticeBanner(
                            text: err,
                            icon: Icons.error_outline_rounded,
                            error: true,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _info(BuildContext context, BenchmarkSession s) {
    final d = s.device;
    final started = s.startedAt
        .toLocal()
        .toIso8601String()
        .substring(0, 16)
        .replaceFirst('T', ' ');
    return AppCard(
      child: Column(
        children: [
          InfoRow(
            'SoC',
            d.soc.isEmpty ? 'unknown' : d.soc,
            icon: Icons.memory_rounded,
          ),
          InfoRow('OS', osLabel(d), icon: Icons.phone_android_rounded),
          InfoRow('Model', s.modelName, icon: Icons.view_in_ar_rounded),
          InfoRow('Input', s.inputName, icon: Icons.image_outlined),
          InfoRow(
            'Started',
            '$started · app ${s.appVersion}',
            icon: Icons.schedule_rounded,
          ),
        ],
      ),
    );
  }
}
