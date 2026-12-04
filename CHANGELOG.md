# Changelog

All notable changes to this project are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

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

[Unreleased]: https://github.com/danielyatacoblas/stocklens/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/danielyatacoblas/stocklens/releases/tag/v0.1.0
