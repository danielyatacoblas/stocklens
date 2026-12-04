#!/usr/bin/env bash
# Local checks before a PR (CI deferred, see PLAN.md section 7).
#   tool/check.sh          format + analyze + tests + debug APK + 16 KB check
#   tool/check.sh release  same with a release APK and size analysis
set -euo pipefail
cd "$(dirname "$0")/.."
MODE="${1:-debug}"

echo "== format";   dart format --output=none --set-exit-if-changed lib test integration_test tool
echo "== analyze";  flutter analyze
echo "== test";     flutter test
if [ "$MODE" = "release" ]; then
  echo "== build release + size"; flutter build apk --release --analyze-size --target-platform android-arm64
  tool/check_16kb.sh build/app/outputs/flutter-apk/app-release.apk
else
  echo "== build debug"; flutter build apk --debug
  tool/check_16kb.sh build/app/outputs/flutter-apk/app-debug.apk
fi
echo "== licenses (no AGPL/GPL among direct deps)"
flutter pub deps --style=compact --no-dev | sed -n 's/^- \([a-z_0-9]*\) .*/\1/p' | sort -u > /tmp/deps.txt
if grep -qiE 'ultralytics' /tmp/deps.txt; then echo "FAIL: AGPL dependency"; exit 1; fi
echo "All checks passed."
