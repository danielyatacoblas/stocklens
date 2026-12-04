# 0002 · Accelerator choice: probe, then NPU → GPU → CPU with visible reasons

- Status: accepted
- Date: 2026-12-03

## Context

Accelerator support depends on the SoC, OS version, ABI, vendor runtime and even the model: an engine can compile and still compute wrong numbers (fp16 / NPU precision), or the runtime can quietly place the whole graph on CPU. Users and recruiters should see what really runs.

## Decision

1. `probeAccelerators` removes options that cannot work, with a human reason (non-Qualcomm SoC, API < 31, missing runtime, 32-bit only, iOS < 16).
2. `openWithFallback` tries NPU → GPU → CPU (or from the user's choice). A build error or a CPU-only effective placement counts as a fallback event.
3. GPU/NPU engines are checked once against a plain CPU interpreter (`verifyCompiledModel`, 1 % of the output range) and flagged when they disagree.

## Consequences

- The UI shows the active accelerator and every skipped step; the benchmark export stores them.
- Emulator result (2026-12-03, API 37 x86_64): NPU skipped, GPU fails to compile (no OpenCL), CPU runs — the chain behaves as designed.
- One extra inference at engine start for the parity check.
