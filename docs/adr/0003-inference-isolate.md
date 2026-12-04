# 0003 · Inference in a dedicated worker isolate with one frame in flight

- Status: accepted
- Date: 2026-12-03

## Context

YUV→tensor conversion, a 320×320 inference and anchor decoding over 19,206 anchors take tens of milliseconds. Doing any of it on the UI isolate causes jank; queuing camera frames makes latency grow without bound.

## Decision

- Each `Detector` owns a worker isolate that builds the `CompiledModel` and runs conversion → inference → decoding → NMS. The UI sends frame planes as `TransferableTypedData` and receives only boxes and timings.
- `FramePipeline` keeps at most one frame in flight and drops (and counts) the rest.
- The per-frame pipeline (`processFrame`) is a pure function, unit-tested with a fake engine; the isolate protocol is tested with a real isolate.

## Consequences

- UI stays responsive; dropped-frame rate is a visible metric.
- The compiled model is created and run on the same isolate (relevant for thread-affine GPU drivers).
- One copy of each frame per processed frame (cheap compared with inference).
