# 0001 · LiteRT CompiledModel as the inference engine

- Status: accepted
- Date: 2026-12-03

## Context

The app needs one object-detection model running on CPU, GPU and NPU on Android, and on CPU, Metal and Core ML on iOS, so the benchmark compares the same graph everywhere. Options considered: `flutter_litert` 4.2.0 (LiteRT, Apache-2.0), `tflite_flutter` 0.12.1 (declared unmaintained by its successor), ML Kit (accelerator not selectable from Dart), `ultralytics_yolo` (AGPL-3.0), `flutter_onnxruntime` 1.10.0 (execution providers per platform not verified).

## Decision

Use `flutter_litert` 4.2.0 and its `CompiledModel` API for every accelerator: `{cpu}`, `{gpu, cpu}`, `{npu, cpu}` at fp32. The engine sits behind the `Detector` interface.

## Consequences

- One API for all accelerators; `model.accelerators` and `isFullyAccelerated` report what actually ran.
- Since 4.0.0 `CompiledModel` is the only GPU path on Android; it is float32-only, so the model must be float32 (13.8 MB).
- Android NPU requires an app-provided Qualcomm runtime (not bundled; ~110 MB per HTP generation).
- A second engine (ONNX Runtime) can be added behind `Detector` without touching the UI.
