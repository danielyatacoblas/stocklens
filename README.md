# StockLens — count a shelf in seconds

**On-device product counting for minimarkets, corner stores (bodegas) and shelf stockers. Point the phone at a shelf, get the count and a restock list — offline, with no image ever leaving the phone.**

[![CI](https://github.com/danielyatacoblas/stocklens/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/danielyatacoblas/stocklens/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/danielyatacoblas/stocklens?sort=semver)](https://github.com/danielyatacoblas/stocklens/releases/latest)
![Flutter](https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter)
![On-device AI](https://img.shields.io/badge/AI-on--device-0E9AA7)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

<p align="center">
  <a href="https://github.com/danielyatacoblas/stocklens/releases/latest/download/stocklens-arm64-v8a.apk">
    <img alt="Download APK (arm64)" src="https://img.shields.io/badge/Download_APK-arm64--v8a-0E9AA7?style=for-the-badge&logo=android&logoColor=white" height="56">
  </a>
</p>

![StockLens showcase](docs/showcase.png)

<p align="center">
  <img src="docs/qr-download.svg" width="180" alt="QR code: direct APK download"><br>
  <sub>Scan to download the latest arm64 APK · other ABIs on the <a href="https://github.com/danielyatacoblas/stocklens/releases/latest">Releases page</a></sub>
</p>

_Flutter · LiteRT on-device vision (CPU / GPU / NPU) · EfficientDet-Lite0 · Android (iOS-ready code base)_ — _Resumen en español: [README.es.md](README.es.md)_

---

## The problem

A neighbourhood minimarket restocks every morning. Someone walks the aisles with a notebook and counts each shelf by hand: bottles, cups, fruit, kitchenware. With a few dozen products per shelf that is minutes per shelf, every day, and the numbers end up on paper that nobody can compare week to week.

## Who it is for

- **Owners of bodegas and minimarkets** who want to know what to reorder without a full inventory system.
- **Stockers (reponedores)** who walk the morning round and need a restock list per shelf.
- **Small chains** that want comparable shelf counts across days without sending store photos to a cloud.

## What it does

| | |
|---|---|
| **Scan a shelf** | Live camera with rounded boxes over each product and a big running count. Freeze it, save it to a shelf. |
| **Restock report per shelf** | Each shelf has a planogram (how many of each product it holds full). A scan becomes fill %, units missing per product and a one-line restock list ("Bring 12 bottles and 4 cups"). |
| **Store dashboard** | Scans this week, items counted, estimated time saved, shelf report cards with fill level, recent scans, category filters. |
| **History** | Calendar with the days that have scans; open any day and any scan. |
| **Private and offline** | The model runs on the phone. No account, no analytics, no uploads. |
| **Benchmark (pro)** | Runs the same model on CPU, GPU and NPU with warmup, cooldown and thermal tracking: p50/p95 latency, FPS, battery temperature, parity vs CPU. CSV/JSON export. |

**Value, in numbers (estimate).** Counting by hand ≈ 2.5 s per item (an assumption shown in the app, not a measurement). A 48-bottle shelf ≈ 2 minutes by hand vs ≈ 10 s with StockLens. Six shelves a day ≈ 10 minutes saved per morning round. The app computes its "time saved" figure from each scan's real duration and this stated assumption.

## Light and dark

Light, dark or "follow the system", picked in **Settings → Appearance**. The choice is saved on the device and the switch animates. Every text/background pair meets WCAG AA (≥ 4.5:1) in both themes, checked by a unit test; goldens cover both themes.

| Light | Dark |
|---|---|
| <img src="docs/screenshots/01_store.png" width="260" alt="Store dashboard, light theme"> | <img src="docs/screenshots/dark/store.png" width="260" alt="Store dashboard, dark theme"> |
| <img src="docs/screenshots/05_history.png" width="260" alt="History calendar, light theme"> | <img src="docs/screenshots/dark/history.png" width="260" alt="History calendar, dark theme"> |

<p align="center"><img src="docs/theme-switch.gif" width="280" alt="Switching between light and dark themes in Settings"></p>

## Demo mode

The app ships with a sample store (*Minimarket La Esquina*: 6 shelves, 3 weeks of scans) so every screen can be explored right away. Sample data is labelled and can be cleared in Settings. Without the model file, or with `--dart-define=DEMO=true`, a **simulated engine** draws detections on an illustrated sample shelf; every number it produces is marked as simulated.

## Architecture

```mermaid
flowchart LR
  CAM[camera 0.12.2<br/>image stream] --> GATE{frame in flight?}
  GATE -- yes --> DROP[drop + count]
  GATE -- no --> ISO[Worker isolate:<br/>YUV/BGRA to tensor]
  ISO --> DET[Detector interface]
  DET --> SEL{Accelerator}
  SEL --> NPU[NPU: Qualcomm HTP / Core ML]
  SEL --> GPU[GPU: OpenCL-GL / Metal]
  SEL --> CPU[CPU: XNNPACK]
  NPU -. fails .-> GPU -. fails .-> CPU
  NPU & GPU & CPU --> POST[Anchor decode + NMS + count]
  POST --> CTRL[Count controller]
  CTRL --> SCAN[Scan repository:<br/>shelves, planograms, history]
  SCAN --> UI[Store dashboard · Restock report · Calendar]
  THERM[Thermal status + headroom<br/>+ battery temp] --> BENCH[Benchmark runner to CSV/JSON]
  DET --> BENCH
```

| Layer | Contents |
|---|---|
| `lib/core/design` | Design system: tokens (color, spacing, radii, shadows, motion), theme, components (BrandHeader, AppCard, PillChip, AnimatedCount, FillBar, ScanCard, ShelfThumbnail, MonthCalendar, AcceleratorBarChart…) |
| `lib/domain` | `Detector`, `ThermalSource`, `FrameSource`; entities `Detection`, `FrameData`, `Shelf`, `ShelfScan`, `BenchmarkRun` |
| `lib/application` | Fallback chain + capability probe, backpressure pipeline, metrics (ring buffer, percentiles), benchmark runner, scan repository, count/benchmark controllers |
| `lib/workers` | Pure Dart running in the worker isolate: image conversion, EfficientDet anchor decoding, NMS, isolate protocol |
| `lib/infrastructure` | `LiteRtDetector` (`flutter_litert` CompiledModel), camera source, device/thermal platform channel, CSV/JSON export, demo store and simulated engine |
| `lib/presentation` | Store, History, Scan, Shelf report, Benchmark, Results, Settings, About, Onboarding |

More: [architecture](docs/architecture.md) · [decision records](docs/adr/) · [changelog](CHANGELOG.md) · [contributing](CONTRIBUTING.md)

**Real-time without jank.** Frames are converted, inferred and post-processed in a worker isolate; the UI isolate only receives boxes and timings. One frame in flight; extra frames are dropped and counted so latency never grows with a queue.

**State.** No state-management package: `ChangeNotifier` + `ListenableBuilder` and an `InheritedNotifier` for app state and dependency injection. Every platform touchpoint (camera, model, thermal, clock, storage) is injectable, which is what makes the widget and golden tests deterministic.

## Accelerators

| Accelerator | Android | iOS | Fallback |
|---|---|---|---|
| NPU | Qualcomm HTP via LiteRT, API 31+, app-provided vendor runtime | Core ML / Neural Engine, iOS 16+ | GPU, then CPU |
| GPU | LiteRT OpenCL/GL accelerator (arm64, x86_64) | Metal | CPU |
| CPU | XNNPACK | XNNPACK | — |

`Auto` walks NPU → GPU → CPU and the UI shows each skipped step with its reason (non-Qualcomm SoC, runtime not bundled, API < 31, build error, runtime narrowed the graph to CPU). GPU/NPU engines are checked once against a plain-CPU interpreter (`verifyCompiledModel`, 1 % tolerance).

## Benchmark results

Methodology: same input for every accelerator, 5 s warmup discarded, 60 s measured per accelerator, cooldown until thermal status and battery temperature (±0.5 °C) return to the session start (max 3 min), accelerator order rotated between sessions. Latency = conversion + inference + postprocess per frame.

| Device | SoC | OS | Accelerator | p50 ms | p95 ms | FPS | Δ°C 60 s | Δ% battery 10 min |
|---|---|---|---|---|---|---|---|---|
| _(low end)_ | | | CPU / GPU | | | | | |
| _(mid range)_ | | | CPU / GPU / NPU | | | | | |
| _(high end)_ | | | CPU / GPU / NPU | | | | | |
| _(iPhone)_ | | | CPU / Metal / Core ML | | | | | |

_Pending the first real-device run._ Reference point: the real EfficientDet-Lite0 runs at ~61–75 ms per inference on a desktop CPU in the host test (`test/model`).

## Tests

```bash
flutter test                 # unit + widget + golden (+ real-model smoke test if fetched)
tool/check.sh                # format, analyze, tests, debug APK, Android 16 KB page check
```

| Suite | Covers |
|---|---|
| Unit | YUV420/NV21/BGRA → tensor (rotation, letterbox), EfficientDet anchors and output layouts (logits or probabilities), NMS, p50/p95, FPS window, fallback chain, capability probe, backpressure, benchmark runner on a fake clock, CSV/JSON export, isolate protocol, scan repository and restock math |
| Real model | The fetched EfficientDet-Lite0 on the host CPU: input size, output layout, full pipeline (skipped when not fetched) |
| Widget | Store dashboard, filters, history calendar, shelf report, scan → save → report flow, accelerator selector, results, settings, onboarding |
| Golden | Store, History, Shelf report, Onboarding, Benchmark (idle and with results), metrics overlay, results table, Settings — light and dark |

141 tests on 2026-12-03: 83 unit, 1 real-model, 39 widget, 18 golden.

**Integration, 2026-12-03, Android emulator (API 37, x86_64): 2/2 passed** (`flutter test integration_test -d <emulator>`). On the emulator the fallback chain skips NPU (not a Qualcomm SoC), GPU fails to compile (no OpenCL on emulators, as documented by `flutter_litert`) and the model runs on CPU at ~45 ms per inference after a ~440 ms first frame. Emulator numbers, not phone benchmarks.
| Integration (`integration_test`) | Store → Scan → Save → Report → Benchmark flow with a fixed frame source; the bundled EfficientDet-Lite0 through the real worker isolate, LiteRT and fallback chain on the device |

**Android 16 KB pages:** `tool/check_16kb.sh` verifies `zipalign -P 16` and the LOAD-segment alignment of every 64-bit `.so` (LiteRT, GPU accelerator, camera, Flutter). Passes.

## Install the APK

Release APKs are split per ABI (most phones: `arm64-v8a`). Sizes on 2026-12-03: **arm64-v8a 40.2 MB**, armeabi-v7a 33.1 MB, x86_64 44.2 MB — 13.8 MB of each is the model. The only permission requested is `CAMERA` (the camera plugin's audio/storage permissions are removed in the manifest).

```bash
flutter build apk --release --split-per-abi
adb install build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

_The current release build is signed with the debug key; a store build needs a real keystore._

From source:

```bash
flutter pub get
dart run tool/fetch_models.dart --yes    # EfficientDet-Lite0 float32 (13.8 MB), SHA-256 checked
flutter run --profile                    # physical device
flutter run --dart-define=DEMO=true      # simulated engine + sample shelf (emulator, demos)
```

NPU on Android needs the Qualcomm runtime (`flutterLitert.qualcommNpuRuntimeDir`, see the `flutter_litert` README) and `--dart-define=NPU_RUNTIME_BUNDLED=true`. iOS: code ready (Metal, Core ML, device channel in `AppDelegate.swift`), not built yet — needs a Mac.

## Models and licenses

| Component | Version | License | Source |
|---|---|---|---|
| EfficientDet-Lite0 float32 (MediaPipe) | 13,836,895 B, SHA-256 `40338edf…bf58` | Apache-2.0 | [litert-community/MediaPipe-ObjectDetector-EfficientDet-Lite0](https://huggingface.co/litert-community/MediaPipe-ObjectDetector-EfficientDet-Lite0), linked from the [MediaPipe Object Detector docs](https://developers.google.com/edge/mediapipe/solutions/vision/object_detector) |
| `flutter_litert` | 4.2.0 | Apache-2.0 | pub.dev |
| `camera` | 0.12.2 | BSD-3-Clause | pub.dev |
| `path_provider` | 2.1.6 | BSD-3-Clause | pub.dev |
| `material_ui` | 1.12.0 | BSD-3-Clause | pub.dev |
| `google_fonts` | 9.0.0 | BSD-3-Clause | pub.dev |
| Manrope font (bundled) | 7 static weights | SIL OFL 1.1 | fonts.gstatic.com via google_fonts; license in `assets/fonts/OFL.txt` |
| `crypto` (dev, model checksum) | 3.0.8 | BSD-3-Clause | pub.dev |

Not used on purpose: Ultralytics / YOLO packages and weights (AGPL-3.0). The model file is not committed (`tool/fetch_models.dart`).

**Font:** Manrope (SIL OFL 1.1) is bundled in `assets/fonts/` (7 weights, ~660 KB, fetched once with SHA-256 checks by `tool/fetch_fonts.dart`) and runtime font fetching is disabled, so the app makes no network requests at all.

## Limitations

- Android NPU = Qualcomm HTP only, with an app-provided vendor runtime; other SoCs fall back (shown in the UI).
- COCO classes (bottle, cup, banana…): good for a demo shelf, not for telling two brands of soda apart. A store-specific model is on the roadmap.
- Not yet measured on physical devices: FPS, latency, thermals, per-SoC parity.
- Shelves and scans are kept in memory in this version.

## Roadmap

Local persistence (SQLite) · custom model for a store's own products, with planograms per SKU · export of the restock list (PDF/WhatsApp) · thermal auto-throttling · gyroscope-stabilised boxes · second engine (`flutter_onnxruntime`) behind the same `Detector` interface.

## Author

[danielyatacoblas](https://github.com/danielyatacoblas)

## License

MIT — see [LICENSE](LICENSE). Model weights keep their own license (Apache-2.0).
