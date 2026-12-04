#!/usr/bin/env bash
# Cold-start A/B: time from Dart main() to the first rasterized frame, as
# logged by lib/main.dart ("StockLens startup: first frame N ms"), and the
# time spent reading the model ("model read N ms").
#
#   flutter build apk --release --target-platform android-x64
#   tool/measure_startup.sh build/app/outputs/flutter-apk/app-release.apk 10
#
# Build once without and once with --dart-define=EAGER_MODEL=true to compare.
# Each run force-stops the app and clears logcat, so every launch is cold.
set -euo pipefail
APK="$1"; RUNS="${2:-10}"
PKG="${PKG:-io.github.danielyatacoblas.stocklens}"
ADB="${ADB:-adb}"

"$ADB" install -r "$APK" >/dev/null
for i in $(seq 1 "$RUNS"); do
  "$ADB" shell am force-stop "$PKG"
  sleep 1
  "$ADB" logcat -c
  # -W waits for Android's first frame; TotalTime includes process start.
  total=$("$ADB" shell am start -W -n "$PKG/.MainActivity" | awk '/TotalTime/ {print $2}')
  ms=""
  for _ in $(seq 1 30); do
    ms=$("$ADB" logcat -d -s flutter | sed -n 's/.*first frame \([0-9]*\) ms.*/\1/p' | tail -1)
    [ -n "$ms" ] && break
    sleep 0.5
  done
  sleep 2  # lazy mode reads the model right after the first frame
  model=$("$ADB" logcat -d -s flutter | sed -n 's/.*model read \([0-9]*\) ms.*/\1/p' | tail -1)
  echo "run $i: flutter_first_frame_ms=$ms model_read_ms=$model android_total_ms=$total"
done
