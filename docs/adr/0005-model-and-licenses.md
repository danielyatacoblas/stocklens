# 0005 · Model and license policy: EfficientDet-Lite0 (Apache-2.0), no AGPL

- Status: accepted
- Date: 2026-12-03

## Context

The app may be offered to store owners, so every component must allow commercial use. Ultralytics YOLO packages and weights are AGPL-3.0 (or a paid licence). The model must be float32 for `CompiledModel`.

## Decision

- Model: MediaPipe EfficientDet-Lite0 float32 (Apache-2.0), 13,836,895 bytes, SHA-256 `40338edf5ec70d43e318b0a716a84d4564cd1802759a7a07170c7e43796dbf58`, from Google's `litert-community` repository linked by the MediaPipe docs. Fetched by `tool/fetch_models.dart`, never committed.
- Fonts: Manrope (SIL OFL 1.1), bundled with its licence; runtime font fetching disabled.
- Dependencies: Apache-2.0 / BSD / MIT only, pinned to exact versions.

## Consequences

- COCO classes (bottle, cup, fruit…) are enough for a demo shelf, not for telling brands apart; a store-specific model is on the roadmap with its own licence record.
- The app makes no network requests.
