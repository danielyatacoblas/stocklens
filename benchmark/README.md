# Benchmark results

Exported JSON/CSV from real devices go in `results/`, one file per session:
`stocklens-<date>-<device>.json`. Copy them off the phone with:

```
adb shell run-as io.github.danielyatacoblas.stocklens ls app_flutter/benchmarks
adb exec-out run-as io.github.danielyatacoblas.stocklens cat app_flutter/benchmarks/<file>.json > results/<file>.json
```

Schema: `stocklens-bench/1` (see `lib/domain/entities/benchmark_run.dart`). Each run stores the requested
accelerator, the effective one after fallback, parity vs CPU, p50/p95/mean latency (total and inference),
FPS, frames, one thermal sample per second and errors.

Control measurements outside the app: LiteRT `benchmark_model` (pure model latency) and Perfetto /
Android GPU Inspector traces; Xcode Instruments + Core ML Performance report on iOS.
