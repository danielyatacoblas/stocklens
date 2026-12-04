# StockLens — count a shelf in seconds

**On-device product counting for minimarkets, corner stores (bodegas) and shelf stockers. Point the phone at a shelf and get the count and a restock list. It works offline, and no image ever leaves the phone.**

[![CI](https://github.com/danielyatacoblas/stocklens/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/danielyatacoblas/stocklens/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/danielyatacoblas/stocklens?sort=semver)](https://github.com/danielyatacoblas/stocklens/releases/latest)
![Flutter](https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter)
![On-device AI](https://img.shields.io/badge/AI-on--device-097B85)
![Tests](https://img.shields.io/badge/tests-203%20passing-2E7D32)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

<p align="center">
  <img src="docs/demo.gif" width="300" alt="StockLens demo: scan a shelf, save it, read the restock report, export it, run the benchmark">
  <br><sub>30-second tour · <a href="docs/demo.mp4">full video (MP4)</a></sub>
</p>

<p align="center">
  <a href="https://github.com/danielyatacoblas/stocklens/releases/latest/download/stocklens-arm64-v8a.apk">
    <img alt="Download APK (arm64)" src="https://img.shields.io/badge/Download_APK-arm64--v8a-097B85?style=for-the-badge&logo=android&logoColor=white" height="56">
  </a>
</p>

![StockLens showcase](docs/showcase.png)

_Flutter · LiteRT on-device vision (CPU / GPU / NPU) · EfficientDet-Lite0 · Android (iOS-ready code base)_ · _Resumen en español: [README.es.md](README.es.md)_

## Scan to install

<p align="center">
  <img src="docs/qr-download.svg" width="180" alt="QR code: direct download of the latest arm64 APK"><br>
  <sub>The QR code points to <code>releases/latest/download/stocklens-arm64-v8a.apk</code>, so it always gets the newest release. Other ABIs are on the <a href="https://github.com/danielyatacoblas/stocklens/releases/latest">Releases page</a>.</sub>
</p>

## The problem

A neighbourhood minimarket restocks every morning. Someone walks the aisles with a notebook and counts each shelf by hand: bottles, cups, fruit, kitchenware. A shelf with a few dozen products takes minutes, every day. The numbers end up on paper, and nobody can compare them week to week. Inventory systems that could help are built for chains: they need barcodes on every item, a back office and a monthly fee.

## Purpose and objective

**Purpose:** give a small store the shelf count and the restock list a chain gets from its systems, using only the phone the owner already has.

**Objective of this release:** a working Android app that:

1. counts the products on a shelf from the live camera, on the phone, with no network;
2. turns each count into a restock report: fill %, units missing per product, and one sentence a stocker can act on;
3. proves how fast that runs on CPU, GPU and NPU, with a reproducible benchmark.

## The solution

| | |
|---|---|
| **Scan a shelf** | The live camera draws rounded boxes over each product, with a big running count. Freeze it and save it to a shelf. |
| **Restock report** | Each shelf has a planogram: how many of each product it holds when full. A scan becomes fill %, units missing per product and one line such as "Bring 12 bottles and 4 cups". |
| **Export and copy** | **Export CSV** saves the report (one row per product: counted, capacity, missing). **Copy list** puts the restock list on the clipboard, ready to paste into a chat with the supplier. |
| **Store dashboard** | Scans this week, items counted, estimated time saved, shelf report cards with fill level, recent scans, category filters. |
| **History** | A calendar shows the days with scans; open any day and any scan. |
| **Light and dark** | Light, dark or "follow the system", with an animated switch. WCAG AA contrast in both themes. |
| **Accessible** | 48 dp tap targets, screen-reader labels with values for charts and gauges, layouts that hold at 200 % text. |
| **Private and offline** | The model runs on the phone. No account, no analytics, no uploads. The only permission is `CAMERA`. |
| **Benchmark (pro)** | Runs the same model on CPU, GPU and NPU with warmup, cooldown and thermal tracking: p50/p95 latency, FPS, battery temperature, parity vs CPU. CSV/JSON export. |

| Light | Dark |
|---|---|
| <img src="docs/screenshots/01_store.png" width="240" alt="Store dashboard, light theme"> | <img src="docs/screenshots/dark/store.png" width="240" alt="Store dashboard, dark theme"> |
| <img src="docs/screenshots/07_report_actions.png" width="240" alt="Restock report with Copy list and Export CSV"> | <img src="docs/screenshots/dark/scan.png" width="240" alt="Live scan, dark theme"> |

<p align="center"><img src="docs/theme-switch.gif" width="240" alt="Switching between light and dark themes in Settings"></p>

**Demo mode.** The app ships with a sample store (*Minimarket La Esquina*: 6 shelves, 3 weeks of scans), so every screen can be explored right away. Sample data is labelled and can be cleared in Settings. Without the model file, or with `--dart-define=DEMO=true`, a **simulated engine** draws detections on an illustrated sample shelf, and every number it produces is marked as simulated. The demo video above uses this mode, because the emulator has no camera.

## Who it is for

- **Owners of bodegas and minimarkets** who want to know what to reorder without a full inventory system.
- **Stockers (reponedores)** who walk the morning round and need a restock list per shelf.
- **Small chains** that want comparable shelf counts across days without sending store photos to a cloud.
- **Mobile and ML engineers** who want a reference for on-device vision in Flutter: isolate inference, accelerator fallback and an honest benchmark.

## Value proposition and business model

> **Proposal, not validated with customers.** The figures below are assumptions, labelled as such.

**Value, in numbers (estimate).** Counting by hand takes about 2.5 s per item. That figure is an assumption shown in the app, not a measurement. A 48-bottle shelf takes about 2 minutes by hand and about 10 s with StockLens. Six shelves a day saves about 10 minutes per morning round. The app computes its "time saved" figure from each scan's real duration and this stated assumption.

**Why on-device matters to this customer:** it works with weak or no mobile data, it costs nothing per scan, and store photos never leave the phone.

**Possible business model (proposal):**

| Tier | For | What | Price idea |
|---|---|---|---|
| Free | One store | Scan, restock report, export, history on the phone | Free, no account |
| Pro | Owner with 2-5 stores | Sync between phones, weekly report, supplier lists | Monthly subscription; price to test with users |
| Custom model | Chains, distributors | A detector trained on their own SKUs and planograms | Per-project fee |

Distributors (beverages, snacks) are a second channel: a restock list per shop is a sales lead for their route.

## Architecture and engineering practices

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
  SCAN --> EXP[CSV export · clipboard]
  THERM[Thermal status + headroom<br/>+ battery temp] --> BENCH[Benchmark runner to CSV/JSON]
  DET --> BENCH
```

| Layer | Folder | Responsibility |
|---|---|---|
| Domain | `lib/domain` | Ports (`Detector`, `DetectorFactory`, `FrameSource`, `ThermalSource`) and immutable entities (`Detection`, `Shelf`, `ShelfScan`, `BenchmarkRun`). Pure Dart. |
| Workers | `lib/workers` | Code that runs inside the inference isolate: image conversion, EfficientDet anchor decoding, NMS, isolate protocol. |
| Application | `lib/application` | Fallback chain and capability probe, backpressure pipeline, metrics, benchmark runner, scan repository, lazy model loading, controllers. |
| Infrastructure | `lib/infrastructure` | `LiteRtDetector` (`flutter_litert` `CompiledModel`), camera, device/thermal platform channel, CSV/JSON export, demo store and simulated engine. |
| Design system | `lib/core/design` | Tokens, light/dark theme, accessible components (`TapTarget`, `PillChip`, `BrandHeader`, charts). |
| Presentation | `lib/presentation` | Store, History, Scan, Shelf report, Benchmark, Results, Settings, About, Onboarding. |

**Key decisions** (each one has a record in [`docs/adr/`](docs/adr/)):

- **Inference in a worker isolate, one frame in flight** ([ADR 0003](docs/adr/0003-inference-isolate.md)). The UI isolate gets boxes and timings only, never pixels. Extra frames are dropped and counted, so latency never grows with a queue.
- **LiteRT `CompiledModel` behind a `Detector` port** ([ADR 0001](docs/adr/0001-litert-compiledmodel.md)). One engine reaches CPU, GPU and NPU. The UI never imports it.
- **Visible fallback NPU → GPU → CPU** ([ADR 0002](docs/adr/0002-accelerator-fallback-chain.md)). Each skipped step is shown with its reason, and GPU/NPU output is checked against the CPU.
- **No state-management package** ([ADR 0004](docs/adr/0004-state-management.md)). `ChangeNotifier` and an `InheritedNotifier`. Every platform touchpoint is injected, which makes widget and golden tests deterministic.
- **Apache-2.0 model, no AGPL** ([ADR 0005](docs/adr/0005-model-and-licenses.md)).
- **The model loads after the first frame** ([performance notes](docs/performance.md)).

<details>
<summary>Repository structure</summary>

```text
lib/
  app/              app widget, AppState, dependency container, version
  application/      use cases: fallback chain, pipeline, metrics, benchmark, lazy model loading
  core/design/      design tokens, theme, accessible components
  domain/           ports and entities (pure Dart)
  infrastructure/   LiteRT, camera, platform channel, export, demo engine
  presentation/     screens, widgets, illustrations
  workers/          code that runs inside the inference isolate
test/
  unit/             pure logic, contrast, export, lazy loading
  widget/           screens, flows, accessibility guidelines
  goldens/          key screens, light and dark
  model/            the real model on the host CPU (skipped without it)
integration_test/   app flow and the real model on a device
tool/               model/font fetchers, 16 KB check, startup measurement, QR and showcase generators
docs/               architecture, ADRs, performance, screenshots, demo media
benchmark/          how to pull and compare benchmark exports
android/ ios/       platform code (device channel: thermal, battery, SoC)
```

</details>

More: [architecture](docs/architecture.md) · [decision records](docs/adr/) · [performance](docs/performance.md) · [changelog](CHANGELOG.md) · [contributing](CONTRIBUTING.md) · [security](SECURITY.md)

**Engineering practices:** gitflow with protected branches, Conventional Commits, one PR per change, CI on every PR, Keep a Changelog with SemVer, signed release builds with checksums, architecture decision records.

## Branching strategy

| Branch | Comes from | Goes to | Purpose |
|---|---|---|---|
| `main` | — | — | What is released. Every merge is tagged (`vX.Y.Z`) and gets a GitHub Release. Protected: PR and green CI required. |
| `staging` | `develop` | `main` | Release candidate, checked before it reaches `main`. Protected like `main`. |
| `develop` | `main` | `staging` | Integration branch. Every feature lands here first. |
| `feature/*`, `chore/*`, `docs/*` | `develop` | `develop` | One change per branch and PR. The branches are kept on the remote as a record. |
| `hotfix/*` | `main` | `main`, then `develop` | Urgent fix to a release; merged back into `develop` so it is not lost. |

Real history of this repository, from the first commit to v0.3.0:

```mermaid
gitGraph
   commit id: "bootstrap"
   branch staging
   branch develop
   branch chore/ci
   commit id: "CI and contribution guide"
   checkout develop
   merge chore/ci
   branch feature/camera-pipeline
   commit id: "camera pipeline"
   checkout develop
   merge feature/camera-pipeline
   branch feature/detector-efficientdet
   commit id: "EfficientDet in an isolate"
   checkout develop
   merge feature/detector-efficientdet
   branch feature/accelerator-fallback
   commit id: "NPU-GPU-CPU fallback"
   checkout develop
   merge feature/accelerator-fallback
   branch feature/thermal-panel
   commit id: "thermal channel"
   checkout develop
   merge feature/thermal-panel
   branch feature/benchmark-mode
   commit id: "benchmark mode"
   checkout develop
   merge feature/benchmark-mode
   branch feature/store-history
   commit id: "shelves and restock math"
   checkout develop
   merge feature/store-history
   branch feature/design-system
   commit id: "design system"
   checkout develop
   merge feature/design-system
   branch feature/app-shell
   commit id: "app shell and screens"
   checkout develop
   merge feature/app-shell
   branch docs/readme
   commit id: "README, ADRs"
   checkout develop
   merge docs/readme
   checkout staging
   merge develop
   checkout main
   merge staging tag: "v0.1.0"
   checkout develop
   branch feature/theme-modes
   commit id: "light, dark, system"
   checkout develop
   merge feature/theme-modes
   branch chore/release-0.2.0
   commit id: "release 0.2.0"
   checkout develop
   merge chore/release-0.2.0
   branch chore/personal-branding
   commit id: "package id and author"
   checkout develop
   merge chore/personal-branding
   checkout staging
   merge develop
   checkout main
   merge staging tag: "v0.2.0"
   checkout develop
   branch feature/export-shelf-report
   commit id: "CSV export, copy list"
   checkout develop
   merge feature/export-shelf-report
   checkout main
   branch hotfix/header-contrast
   commit id: "header text AA"
   checkout main
   merge hotfix/header-contrast tag: "v0.2.1"
   checkout develop
   branch feature/accessibility
   commit id: "a11y pass"
   checkout develop
   merge feature/accessibility
   branch feature/fast-startup
   commit id: "lazy model load"
   checkout develop
   merge feature/fast-startup
   branch chore/merge-v0.2.1
   merge main
   checkout develop
   merge chore/merge-v0.2.1
   branch chore/release-0.3.0
   commit id: "release 0.3.0"
   checkout develop
   merge chore/release-0.3.0
   checkout staging
   merge develop
   checkout main
   merge staging tag: "v0.3.0"
```

## Quality

| Check | Where | Status |
|---|---|---|
| Format, analyze | `dart format`, `flutter analyze` in CI | 0 issues |
| Unit, widget, golden tests | `flutter test` in CI (Windows runner: goldens were generated on Windows) | 203 passing on 2026-12-04 |
| Accessibility | `test/widget/accessibility_test.dart`: six screens × light/dark against Android and iOS tap-target, labeled-target and text-contrast guidelines; 200 % text without overflow | passing |
| Contrast | `test/unit/contrast_test.dart`: every text/background pair ≥ 4.5:1 in both themes | passing |
| Integration | `integration_test/` on an Android emulator (API 37): app flow, and the real model through LiteRT and the fallback chain | 2/2 on 2026-12-03 |
| APK build | CI builds a debug-signed arm64 APK on every PR | passing |
| Android 16 KB pages | `tool/check_16kb.sh` on every release APK | passing |
| Release signing | `apksigner verify --print-certs` on every release APK; `SHA256SUMS.txt` attached | verified |

```bash
flutter test          # unit + widget + golden (+ real-model test if the model was fetched)
tool/check.sh         # format, analyze, tests, debug APK, 16 KB page check
```

On the emulator the fallback chain skips NPU (not a Qualcomm SoC). GPU fails to compile, because emulators have no OpenCL, as `flutter_litert` documents. The model then runs on CPU at about 45 ms per inference. These are emulator numbers, not phone benchmarks.

## Benchmark

**Method.** Every accelerator gets the same input. A 5 s warmup is discarded, then 60 s are measured per accelerator. Between accelerators there is a cooldown until thermal status and battery temperature (±0.5 °C) return to their session-start values, up to 3 minutes. The accelerator order rotates between sessions. Latency is conversion + inference + post-processing per frame. Results export to CSV/JSON (see [`benchmark/`](benchmark/)).

| Accelerator | Android | iOS | Falls back to |
|---|---|---|---|
| NPU | Qualcomm HTP via LiteRT, API 31+, app-provided vendor runtime | Core ML / Neural Engine, iOS 16+ | GPU, then CPU |
| GPU | LiteRT OpenCL/GL (arm64, x86_64) | Metal | CPU |
| CPU | XNNPACK | XNNPACK | — |

| Device | SoC | Accelerator | p50 ms | p95 ms | FPS | Δ°C 60 s |
|---|---|---|---|---|---|---|
| Android emulator (API 37, x86_64) | host CPU | CPU | ~45 (inference only) | — | — | — |
| _Physical phones_ | | CPU / GPU / NPU | _pending_ | | | |

Real-device runs are pending; this table will only list measured numbers. Reference: on a desktop CPU, the real EfficientDet-Lite0 takes 61-75 ms per inference in the host test (`test/model`).

**Startup.** The model is read after the first frame. On the emulator the first-frame median is 643 ms with lazy loading and 762 ms with eager loading, over 12 cold starts each. The method and caveats are in [docs/performance.md](docs/performance.md).

## Try it

**On a phone:** tap the Download button or scan the QR code, then allow installs from your browser. The arm64 APK fits almost every phone from the last six years. Releases are signed with the same key, so new versions install over old ones. v0.1.0 used another application id: uninstall it first. Check a download against `SHA256SUMS.txt` on the release page.

**On an emulator:** take `stocklens-x86_64.apk` from the [latest release](https://github.com/danielyatacoblas/stocklens/releases/latest).

**From source** (Flutter 3.50):

```bash
flutter pub get
dart run tool/fetch_models.dart --yes    # EfficientDet-Lite0 float32 (13.8 MB), SHA-256 checked
flutter run --profile                    # physical device, real model
flutter run --dart-define=DEMO=true      # simulated engine + sample shelf (emulators, demos)
flutter build apk --release --split-per-abi
```

Without a signing file the release build uses the debug key. The published APKs are signed with the author's key, which is not in the repository. NPU on Android needs the Qualcomm runtime (`flutterLitert.qualcommNpuRuntimeDir`, see the `flutter_litert` README) and `--dart-define=NPU_RUNTIME_BUNDLED=true`.

## Road to Google Play and the App Store

Checked on 2026-12-04 against the official pages linked below. Anything that could not be confirmed is marked **[unverified]**.

**Google Play**

| Step | Cost / rule | Source |
|---|---|---|
| Developer account | US$25, one-time | [Play Console Help](https://support.google.com/googleplay/android-developer/answer/6112435) |
| Testing before production (personal accounts created after 13 Nov 2023) | Closed test with at least 12 testers for 14 days in a row | [Play Console Help](https://support.google.com/googleplay/android-developer/answer/14151465) |
| Target API level | New apps and updates must target API 36 from 31 Aug 2026; an extension to 1 Nov 2026 can be requested. StockLens targets 36. The status after the extension is **[unverified]**. | [Android Developers](https://developer.android.com/google/play/requirements/target-sdk) |
| 16 KB page size | Updates without 16 KB support are blocked from 1 Feb 2027. StockLens already passes. | [Android Developers](https://developer.android.com/guide/practices/page-sizes) |
| Data safety form | Required for every app. StockLens collects nothing; the camera is used on the device only. | [Play Console Help](https://support.google.com/googleplay/android-developer/answer/10787469) |
| Privacy policy | Required (camera permission) | [Play Console Help](https://support.google.com/googleplay/android-developer/answer/9859455) |
| Release format | Android App Bundle (`flutter build appbundle`) and Play App Signing | [Android Developers](https://developer.android.com/guide/app-bundle) **[unverified on 2026-12-04]** |

**App Store**

| Step | Cost / rule | Source |
|---|---|---|
| Apple Developer Program | US$99 per year. Fee waivers for some organisations are **[unverified]**. | [developer.apple.com/programs](https://developer.apple.com/programs/) |
| Build toolchain | Xcode 26 and the iOS 26 SDK, required since 28 Apr 2026 | [Upcoming requirements](https://developer.apple.com/news/upcoming-requirements/) |
| Camera permission text, privacy manifest | `NSCameraUsageDescription` is in `Info.plist`. Whether the plugins' privacy manifests are complete is **[unverified]**. | [Apple Developer](https://developer.apple.com/documentation/bundleresources/privacy-manifest-files) **[unverified]** |
| A Mac | Needed to build and upload; the iOS code is ready but not built yet | — |

## Roadmap

- **Next:** benchmark on three physical Android phones (low, mid, high end) and one iPhone; local persistence (SQLite); share sheet for the CSV.
- **Later:** a detector trained on a store's own products with planograms per SKU; thermal auto-throttling; gyroscope-stabilised boxes; a second engine (`flutter_onnxruntime`) behind the same `Detector` interface; a Play Store internal test.

**Known limitations**

- Android NPU means Qualcomm HTP only, with an app-provided vendor runtime. Other SoCs fall back, and the UI says so.
- The model knows COCO classes (bottle, cup, banana…). That is good for a demo shelf, but it cannot tell two brands of soda apart.
- FPS, latency, thermals and per-SoC parity are not measured on physical devices yet.
- Shelves and scans are kept in memory. The CSV export is the way to keep them.
- On a 360 dp-wide phone, calendar day cells are about 42 dp wide, below the 48 dp target.

## Licenses and author

| Component | Version | License |
|---|---|---|
| StockLens source code | this repo | MIT, see [LICENSE](LICENSE) |
| EfficientDet-Lite0 float32 (MediaPipe), 13,836,895 B, SHA-256 `40338edf…bf58` | — | Apache-2.0 ([source](https://huggingface.co/litert-community/MediaPipe-ObjectDetector-EfficientDet-Lite0), [docs](https://developers.google.com/edge/mediapipe/solutions/vision/object_detector)) |
| `flutter_litert` | 4.2.0 | Apache-2.0 |
| `camera` · `path_provider` · `material_ui` · `google_fonts` | 0.12.2 · 2.1.6 · 1.12.0 · 9.0.0 | BSD-3-Clause |
| Manrope font (bundled, 7 weights) | — | SIL OFL 1.1, `assets/fonts/OFL.txt` |

Ultralytics / YOLO packages and weights (AGPL-3.0) are not used, on purpose. The model file is not committed; `tool/fetch_models.dart` downloads it and checks its SHA-256. The fonts are bundled and runtime font fetching is off, so the app makes no network requests at all.

**Author:** [danielyatacoblas](https://github.com/danielyatacoblas)
