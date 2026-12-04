# Changelog

All notable changes to this project are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.3.0] - 2026-12-04

Polish: export, accessibility, faster startup.

### Added
- Restock report: "Export CSV" saves the scan as `stocklens-<shelf>-<yyyyMMdd-HHmm>.csv` in the app documents folder (`reports/`): one row per product with counted, capacity and missing units, plus a total row. The saved path is shown in a snackbar.
- Restock report: "Copy list" copies the restock sentence and one line per missing product to the clipboard.
- Accessibility tests (`test/widget/accessibility_test.dart`): Store, History, Benchmark, Settings, Scan detail and Onboarding pass Flutter's Android and iOS tap target, labeled tap target and text contrast guidelines in light and dark, scrolled end to end; Store, Settings and Scan detail lay out without overflow at 200% text.
- `TapTarget` (48 x 48 dp hit area around a smaller visual), `SplitRow`, `textGrowth`, `contrastRatio` and `readableOn` in the design system.
- Screen reader labels with values for the fill gauge, the accelerator bar chart, the scan trend bars, calendar days and the onboarding page indicator; screen and section titles are marked as headers; stat tiles read as one item.

### Changed
- Pill chips keep their 40 dp look but take taps in a 48 dp target and announce selected/enabled state; theme chips stay tappable with a screen reader.
- Tinted tags darken or outline their text when needed to reach 4.5:1 contrast.
- Shelf report cards, the header tags and row trailers grow or wrap with the system text size instead of overflowing; with large text the scan detail gauge sits above its numbers.
- Startup: the model (13.8 MB) is read right after the first frame instead of before it (`LazyDetectorFactory`). `--dart-define=EAGER_MODEL=true` keeps the old order for A/B; `tool/measure_startup.sh` and `docs/performance.md` have the method and the emulator numbers.

## [0.2.1] - 2026-12-04

### Fixed
- Header eyebrow and subtitle (Store, History, Benchmark, Settings) were white at 80-85 % opacity on teal, about 3.8-4.3:1. They are now fully opaque and meet AA (≥ 4.5:1) in both themes. A widget test covers it.

## [0.2.0] - 2026-12-04

Themes.

### Added
- Light, dark and "follow the system" themes, picked in Settings → Appearance. The choice is saved on the device and restored at launch.
- Animated theme transition.
- Contrast test: every text/background pair in both themes meets WCAG AA (≥ 4.5:1).
- Light and dark screenshots and a theme-switch clip in the README.

### Changed
- Application id and package are now `io.github.danielyatacoblas.stocklens` (Android) and the matching iOS bundle id. Uninstall a v0.1.0 build before installing this one.
- Copyright and author: danielyatacoblas.
- Light header and primary actions use a deeper teal (`#097B85`) so white text passes AA; status colours darkened for the same reason.
- Goldens regenerated for both themes.

## [0.1.0] - 2026-12-04

First public release: the MVP.

### Added
- Live shelf scan: camera stream, on-device EfficientDet-Lite0 (LiteRT `CompiledModel`) in a worker isolate, rounded animated boxes, big running count, per-product list, freeze, save to a shelf.
- Restock report per shelf: planogram, fill rate, units missing per product, one-line restock list, time saved (estimate).
- Store dashboard (week stats, shelf report cards, recent scans, category filters), calendar history, onboarding.
- Accelerator probe and NPU → GPU → CPU fallback chain with visible reasons and a CPU parity check.
- Benchmark mode: warmup, fixed window, cooldown, rotated order, p50/p95 latency, FPS, thermal samples, CSV/JSON export.
- Thermal status, battery temperature and Android thermal headroom through a small platform channel.
- Design system (`lib/core/design`): tokens, theme, reusable components; Manrope bundled (OFL).
- Sample store and simulated engine for demos (`--dart-define=DEMO=true`).
- Unit, widget, golden and integration tests; CI on GitHub Actions; Android 16 KB page check.
- Architecture docs and ADRs.

[Unreleased]: https://github.com/danielyatacoblas/stocklens/compare/v0.3.0...HEAD
[0.3.0]: https://github.com/danielyatacoblas/stocklens/compare/v0.2.1...v0.3.0
[0.2.1]: https://github.com/danielyatacoblas/stocklens/compare/v0.2.0...v0.2.1
[0.2.0]: https://github.com/danielyatacoblas/stocklens/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/danielyatacoblas/stocklens/releases/tag/v0.1.0
