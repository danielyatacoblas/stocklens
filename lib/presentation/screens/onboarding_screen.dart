import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/design/design.dart';
import '../illustrations/onboarding_illustrations.dart';

class _Page {
  const _Page(this.art, this.eyebrow, this.title, this.body);

  final OnboardingArt art;
  final String eyebrow;
  final String title;
  final String body;
}

const _pages = [
  _Page(
    OnboardingArt.count,
    'Count',
    'Count a shelf in seconds',
    'Counting by hand takes minutes per shelf. Point your phone at it and '
        'StockLens counts every product for you.',
  ),
  _Page(
    OnboardingArt.offline,
    'Private',
    'Private and offline',
    'Nothing leaves the phone. Counting runs on the device: no internet, '
        'no account, no uploads.',
  ),
  _Page(
    OnboardingArt.restock,
    'Restock',
    'Know what to restock — and how fast your phone is',
    'Get a restock list for every shelf, and benchmark the CPU, GPU and NPU '
        'of your phone on the same model.',
  ),
];

/// First-launch walkthrough: three illustrated pages, then the app.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  bool get _last => _page == _pages.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() =>
      _controller.nextPage(duration: Motion.normal, curve: Motion.curve);

  void _finish() {
    final nav = Navigator.of(context);
    unawaited(AppScope.read(context).completeOnboarding());
    if (nav.canPop()) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.xl,
                Space.xs,
                Space.sm,
                0,
              ),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: c.header,
                      borderRadius: Radii.all(10),
                    ),
                    child: Icon(
                      Icons.center_focus_strong_rounded,
                      size: 18,
                      color: c.headerInk,
                    ),
                  ),
                  const SizedBox(width: Space.xs),
                  Expanded(child: Text('StockLens', style: t.titleMedium)),
                  AnimatedOpacity(
                    opacity: _last ? 0 : 1,
                    duration: Motion.fast,
                    child: TextButton(
                      key: const ValueKey('onboarding-skip'),
                      onPressed: _last ? null : _finish,
                      child: const Text('Skip'),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                key: const ValueKey('onboarding-pages'),
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) => _PageBody(page: _pages[i]),
              ),
            ),
            Semantics(
              label: 'Page ${_page + 1} of ${_pages.length}',
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _pages.length; i++)
                    AnimatedContainer(
                      duration: Motion.normal,
                      curve: Motion.curve,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == _page ? 26 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _page ? scheme.primary : c.line,
                        borderRadius: Radii.all(Radii.pill),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.xl,
                Space.xl,
                Space.xl,
                Space.lg,
              ),
              child: AnimatedSwitcher(
                duration: Motion.fast,
                child: _last
                    ? PrimaryButton(
                        key: const ValueKey('onboarding-start'),
                        label: 'Get started',
                        icon: Icons.check_rounded,
                        onPressed: _finish,
                      )
                    : PrimaryButton(
                        key: const ValueKey('onboarding-next'),
                        label: 'Next',
                        icon: Icons.arrow_forward_rounded,
                        onPressed: _next,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PageBody extends StatelessWidget {
  const _PageBody({required this.page});

  final _Page page;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.xl),
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.md),
              child: OnboardingIllustration(art: page.art),
            ),
          ),
          Text(
            page.eyebrow.toUpperCase(),
            style: t.labelMedium?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              letterSpacing: 1.6,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: Space.xs),
          Semantics(
            header: true,
            child: Text(
              page.title,
              style: t.headlineSmall,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: Space.sm),
          Text(
            page.body,
            style: t.bodyLarge?.copyWith(color: c.inkSoft, height: 1.4),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Space.lg),
        ],
      ),
    );
  }
}
