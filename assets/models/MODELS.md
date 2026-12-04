# Models

Binary model files are not committed. Fetch them with:

```
dart run tool/fetch_models.dart --yes
```

| File | Model | License | Source | SHA-256 |
|---|---|---|---|---|
| `efficientdet_lite0.tflite` | MediaPipe EfficientDet-Lite0, float32, 320x320, COCO (90 label slots), 13,836,895 B | Apache-2.0 | [litert-community/MediaPipe-ObjectDetector-EfficientDet-Lite0](https://huggingface.co/litert-community/MediaPipe-ObjectDetector-EfficientDet-Lite0) (linked from the [MediaPipe Object Detector docs](https://developers.google.com/edge/mediapipe/solutions/vision/object_detector)) | `40338edf5ec70d43e318b0a716a84d4564cd1802759a7a07170c7e43796dbf58` |
| `labelmap.txt` | Label map for the model above, 90 lines | Apache-2.0 | same repository | `f8803ef7900160c629d570848dfda4175e21667bf7b71f73f8ece4938c9f2bf2` |

Checked 2026-12-03. Not used on purpose: Ultralytics YOLO packages and weights (AGPL-3.0).

Without these files the app starts in **demo mode**: a simulated engine with fixed detections and simulated latencies, labelled as such in every screen.
