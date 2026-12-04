# Startup: reading the model after the first frame

Up to v0.2, `main()` read the whole model (`efficientdet_lite0.tflite`, 13.8 MB) and its label map **before** `runApp`, so the first frame waited for it. From v0.3 the app only checks the asset manifest at startup (a few KB) and reads the model right **after** the first frame, in the background (`LazyDetectorFactory`, `lib/application/lazy_detector_factory.dart`). The first scan rarely waits: by the time the user taps "Scan shelf", the model is usually loaded. If the read fails, the next scan retries it.

The old behaviour stays behind a flag so the two can be compared:

```bash
flutter build apk --release --target-platform android-x64                            # lazy (default)
flutter build apk --release --target-platform android-x64 --dart-define=EAGER_MODEL=true  # eager (v0.2)
tool/measure_startup.sh build/app/outputs/flutter-apk/app-release.apk 6
```

`lib/main.dart` logs two lines that the script reads from logcat: time from `main()` to the first rasterized frame, and time spent reading the model.

## Results

Android emulator (API 37, x86_64) on a Windows laptop. 12 cold starts per mode: two rounds of 6, lazy and eager alternated. 2026-12-04.

| Mode | First frame, median | min / max | Model read, median | Where the read happens |
|---|---|---|---|---|
| Eager (v0.2) | 762 ms | 528 / 2391 ms | 23 ms | before the first frame |
| Lazy (v0.3) | 643 ms | 512 / 978 ms | 380 ms | after the first frame, in the background |

How to read this:

- **On this emulator the model read itself is short** (about 15-60 ms) because the APK sits on a fast SSD. Lazy loading takes that time off the critical path, but on this machine that's tens of milliseconds, not hundreds.
- **The first-frame medians differ by about 120 ms**, more than the read time explains, and eager has a long tail (one run at 2.4 s). The spread is wide and the sample small, so read it as "lazy is not slower and avoids the tail", not as a precise gain.
- **The read takes longer when it runs after the first frame** (about 380 ms) because it shares the CPU with the first frames being drawn. Nobody waits for it at that point.
- **Not measured on physical phones yet.** On a low-end phone with slow storage, reading 13.8 MB is expected to cost more than on this emulator, so the gain should be larger there. That expectation is [unverified].

Raw output of the run: one line per cold start, `flutter_first_frame_ms`, `model_read_ms` and Android's `TotalTime` (which includes process start).
