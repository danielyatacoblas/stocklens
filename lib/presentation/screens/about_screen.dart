import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/design/design.dart';
import '../widgets/common.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const problem = [
    (
      Icons.timer_outlined,
      'Counting by hand is slow',
      'Bodegas and minimarkets count shelves on paper: minutes per shelf, every day.',
    ),
    (
      Icons.center_focus_strong_rounded,
      'Point, count, done',
      'The camera counts the products on a shelf in seconds and compares them with what the shelf should hold.',
    ),
    (
      Icons.assignment_outlined,
      'Restock report per shelf',
      'Each saved scan says what is missing, so the stocker knows what to bring.',
    ),
    (
      Icons.wifi_off_rounded,
      'Works offline',
      'The model runs on the phone. No signal in the back room? No problem.',
    ),
  ];

  static const modelRows = [
    ('Model', 'EfficientDet-Lite0 float32'),
    ('License', 'Apache-2.0'),
    ('Source', 'litert-community on Hugging Face'),
    ('Referenced by', 'MediaPipe Object Detector docs'),
    ('Labels', 'COCO (bottle, cup, bowl, fruit…)'),
  ];

  static const libRows = [
    ('flutter_litert 4.2.0', 'Apache-2.0'),
    ('camera 0.12.2', 'BSD-3-Clause'),
    ('path_provider 2.1.6', 'BSD-3-Clause'),
    ('material_ui 1.12.0', 'BSD-3-Clause'),
    ('google_fonts 9.0.0', 'BSD-3-Clause'),
    ('Manrope font (bundled)', 'SIL OFL 1.1'),
  ];

  static const limits = [
    'Counts COCO object types (bottles, cups, fruit…), not brands or SKUs.',
    'NPU on Android = Qualcomm HTP only, and it needs the vendor runtime bundled in the build.',
    'The LiteRT CompiledModel path is float32-only (no int8 models).',
    'On iOS, Core ML decides which unit (CPU, GPU or Neural Engine) runs each layer.',
    'Scans and settings live in memory for now: closing the app clears them.',
  ];

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: Space.xxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BrandHeader(
              leading: canPop ? BackButton(color: c.headerInk) : null,
              eyebrow: 'About',
              title: 'StockLens',
              subtitle:
                  'On-device shelf counting for bodegas and minimarkets · v${state.deps.appVersion}',
            ),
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
                  const SectionHeader('Who it is for'),
                  AppCard(
                    child: Column(
                      children: [
                        for (final (i, (icon, title, body))
                            in problem.indexed) ...[
                          if (i > 0) const SizedBox(height: Space.md),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              IconBadge(icon, size: 40),
                              const SizedBox(width: Space.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(title, style: t.titleSmall),
                                    const SizedBox(height: 2),
                                    Text(
                                      body,
                                      style: t.bodySmall?.copyWith(
                                        color: c.inkSoft,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.lg),
                  AppCard(
                    color: Theme.of(context).colorScheme.primary
                        .withValues(alpha: 0.1),
                    shadow: false,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        IconBadge(
                          Icons.lock_outline_rounded,
                          color: c.success,
                          size: 40,
                        ),
                        const SizedBox(width: Space.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Privacy', style: t.titleSmall),
                              const SizedBox(height: 2),
                              Text(
                                'Frames never leave the device; no account, no analytics. '
                                'The only network call is the font download below.',
                                style: t.bodySmall?.copyWith(height: 1.4),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.lg),
                  const SectionCard(
                    title: 'Model',
                    icon: Icons.view_in_ar_rounded,
                    child: _KeyValueTable(rows: modelRows),
                  ),
                  const SizedBox(height: Space.md),
                  SectionCard(
                    title: 'Libraries',
                    icon: Icons.widgets_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _KeyValueTable(rows: libRows),
                        const SizedBox(height: Space.xs),
                        NoticeBanner(
                          icon: Icons.font_download_outlined,
                          text: 'Manrope is bundled with the app: no fonts or anything else are downloaded at runtime.',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.md),
                  SectionCard(
                    title: 'Limitations',
                    icon: Icons.rule_rounded,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final l in limits)
                          Padding(
                            padding: const EdgeInsets.only(bottom: Space.xs),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: c.accent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: Space.sm),
                                Expanded(
                                  child: Text(
                                    l,
                                    style: t.bodySmall?.copyWith(height: 1.4),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.lg),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.description_outlined),
                    label: const Text('Open-source licenses'),
                    onPressed: () => showLicensePage(
                      context: context,
                      applicationName: 'StockLens',
                      applicationVersion: state.deps.appVersion,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KeyValueTable extends StatelessWidget {
  const _KeyValueTable({required this.rows});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    return Column(
      children: [
        for (final (i, (k, v)) in rows.indexed) ...[
          if (i > 0) Divider(color: c.line, height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 5,
                  child: Text(
                    k,
                    style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: Space.sm),
                Expanded(
                  flex: 6,
                  child: SelectableText(
                    v,
                    textAlign: TextAlign.right,
                    style: t.bodyMedium?.copyWith(color: c.inkSoft),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
