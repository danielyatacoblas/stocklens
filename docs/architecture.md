# Architecture

StockLens is a Flutter app that counts products on a shelf with an on-device object detector and turns each count into a restock report. The same detector can be benchmarked on CPU, GPU and NPU. This document explains how the code is organised and why. Decisions are recorded in [`adr/`](adr/).

## Layers

```mermaid
flowchart TB
  subgraph presentation["presentation (Flutter widgets)"]
    screens[Screens: Store, History, Scan, Shelf report, Benchmark, Results, Settings, About, Onboarding]
    widgets[Widgets: overlay, charts, sheets]
  end
  subgraph design["core/design"]
    tokens[Tokens + theme] --> components[Reusable components]
  end
  subgraph application["application (state + use cases)"]
    count[CountController]
    bench[BenchmarkController / BenchmarkRunner]
    chain[Accelerator probe + fallback chain]
    pipe[FramePipeline backpressure]
    metrics[MetricsAggregator]
    repo[ScanRepository]
  end
  subgraph domain["domain (pure Dart, no Flutter)"]
    ports[Detector · DetectorFactory · FrameSource · ThermalSource · DeviceInfoSource]
    entities[Detection · FrameData · Shelf · ShelfScan · BenchmarkRun]
  end
  subgraph infrastructure
    litert[LiteRtDetector: flutter_litert CompiledModel]
    camera[CameraFrameSource: camera plugin]
    device[Platform channel: thermal, battery, SoC]
    export[CSV / JSON export]
    demo[Demo store + simulated engine]
  end
  workers["workers (run inside the inference isolate)"]

  presentation --> application
  presentation --> design
  application --> domain
  infrastructure --> domain
  litert --> workers
```

| Layer | Depends on | Rule |
|---|---|---|
| `domain` | nothing | Interfaces (ports) and immutable entities. No Flutter, no plugins. |
| `workers` | `domain` | Pure, synchronous Dart that runs inside the inference isolate: image conversion, output decoding, NMS. Unit-tested with fixed inputs. |
| `application` | `domain` | Controllers (`ChangeNotifier`) and use cases. Talks to the outside only through ports. |
| `infrastructure` | `domain`, `workers` | Adapters for plugins and the platform (LiteRT, camera, method channel, file system). |
| `core/design` | — | Design tokens, theme and reusable widgets. No business logic. |
| `presentation` | everything above | Widgets only; no direct plugin calls. |

## Data flow: one camera frame

```mermaid
sequenceDiagram
  participant Cam as Camera plugin (UI isolate)
  participant Pipe as FramePipeline
  participant W as Worker isolate
  participant RT as LiteRT CompiledModel
  participant C as CountController
  Cam->>Pipe: CameraImage (YUV420 / BGRA)
  alt a frame is already in flight
    Pipe-->>Pipe: drop + count it
  else free
    Pipe->>W: planes as TransferableTypedData
    W->>W: rotate + letterbox + normalize to 320x320 tensor
    W->>RT: run([tensor])
    RT-->>W: box deltas [19206x4] + class scores [19206x90]
    W->>W: decode anchors, threshold, NMS, undo letterbox
    W-->>C: detections + per-stage timings (no pixels)
    C->>C: counts per label, metrics (p50/p95, FPS, drops)
  end
```

- **Backpressure.** One frame in flight; frames that arrive meanwhile are dropped and counted, so latency never grows with a queue ([ADR 0003](adr/0003-inference-isolate.md)).
- **Pixels never cross back.** The UI isolate receives boxes and timings only.
- **Timings per stage** (conversion, inference, post-processing) feed the metrics overlay and the benchmark.

## Accelerators and fallback

`probeAccelerators(DeviceInfo)` removes options that cannot work (NPU needs Qualcomm HTP, API 31+, arm64 and a bundled vendor runtime; Core ML NPU needs iOS 16). `openWithFallback` then tries the remaining ones in order NPU → GPU → CPU. A build that throws, or a runtime that silently places the whole graph on CPU, counts as a fallback and is shown to the user with its reason. GPU/NPU outputs are compared once with a plain CPU interpreter (`verifyCompiledModel`, 1 % tolerance). See [ADR 0002](adr/0002-accelerator-fallback-chain.md).

## Startup

`main()` checks the asset manifest for the model (a few KB) instead of reading it. The first frame is drawn, then `LazyDetectorFactory.warmUp()` reads the 13.8 MB model in the background, so the first scan rarely waits. `--dart-define=EAGER_MODEL=true` restores the old order for A/B. See [performance.md](performance.md).

## Dependency injection

`AppDependencies` holds every platform touchpoint: detector factory, camera, still-frame source, thermal and device sources, benchmark and shelf-report file writers, clock, ticker, onboarding and preferences stores. `main.dart` wires the real ones; tests wire fakes (`test/support/`). `AppScope` (an `InheritedNotifier`) exposes `AppState` to the tree. No service locator, no codegen ([ADR 0004](adr/0004-state-management.md)).

## Error handling

| Failure | Handling |
|---|---|
| Model file missing | App starts with the simulated engine; every screen says "Simulated". |
| Model read fails after startup | `LazyDetectorFactory` reports it on the next scan and retries the read ([performance](performance.md)). |
| Accelerator cannot be built | Next accelerator in the chain; reason shown in the UI and kept in the benchmark export. |
| Camera missing or permission denied | Still sample-shelf frames, with a banner explaining why. |
| Inference error on a frame | Reported in the scan sheet; the pipeline frees the slot and keeps going. |
| Thermal API unsupported (API < 29/30, iOS battery temp) | Field is `null` and hidden; never blocks the benchmark. |
| Benchmark accelerator fails | Recorded as a failed run with its error; the others continue. |

## Testing pyramid

| Level | Where | What |
|---|---|---|
| Unit | `test/unit` | Image conversion with fixed images, anchors and output layouts, NMS, percentiles, fallback chain, capability probe, backpressure, benchmark runner on a fake clock, export, isolate protocol, scan repository, restock math |
| Real model (host) | `test/model` | The fetched EfficientDet-Lite0 on the desktop CPU (skipped without the model) |
| Widget | `test/widget` | Screens and components with fake dependencies, full app flow, shelf report export and copy |
| Accessibility | `test/widget/accessibility_test.dart` | Tap-target, labeled-target and text-contrast guidelines on six screens in both themes; 200 % text without overflow |
| Golden | `test/goldens` | Key screens in light and dark |
| Integration | `integration_test` | App flow and the real model through LiteRT on an Android device or emulator |

Time is injected (`Ticker`, `clock`), so the benchmark runner and the dashboards are tested without waiting and with fixed dates.

## Platform code

- `android/app/src/main/kotlin/.../MainActivity.kt` — `stocklens/device` channel: SoC, API level, thermal status (API 29+), battery temperature, `getThermalHeadroom` (API 30+, rate-limited to one OS call per 10 s).
- `ios/Runner/AppDelegate.swift` — same channel with `ProcessInfo.thermalState` (not built yet: needs a Mac).
- Android 16 KB page size verified on every release (`tool/check_16kb.sh`).
