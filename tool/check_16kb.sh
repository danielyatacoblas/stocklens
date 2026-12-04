#!/usr/bin/env bash
# Verifies Android 16 KB page-size compatibility of an APK:
#   1. zipalign: uncompressed .so entries aligned to 16 KB inside the APK.
#   2. ELF: every LOAD segment of every arm64-v8a / x86_64 .so aligned to >= 2**14.
# Usage: tool/check_16kb.sh [path/to/app.apk]   (default: debug APK)
# Needs ANDROID_HOME with build-tools 36.0.0 and NDK 28.2.13676358.
set -euo pipefail

APK="${1:-build/app/outputs/flutter-apk/app-debug.apk}"
SDK="${ANDROID_HOME:?ANDROID_HOME not set}"
BT="$SDK/build-tools/36.0.0"
NDK_BIN="$SDK/ndk/28.2.13676358/toolchains/llvm/prebuilt/windows-x86_64/bin"
[ -d "$NDK_BIN" ] || NDK_BIN="$SDK/ndk/28.2.13676358/toolchains/llvm/prebuilt/linux-x86_64/bin"
ZIPALIGN="$BT/zipalign"; [ -x "$ZIPALIGN.exe" ] && ZIPALIGN="$ZIPALIGN.exe"
READELF="$NDK_BIN/llvm-readelf"; [ -x "$READELF.exe" ] && READELF="$READELF.exe"

echo "APK: $APK"
echo "== zipalign -c -P 16 -v 4"
if "$ZIPALIGN" -c -P 16 -v 4 "$APK" > /tmp/zipalign16.txt 2>&1; then
  echo "OK: zip entries 16 KB aligned"
else
  grep -E "lib/.*\.so" /tmp/zipalign16.txt | grep -v "(OK" || true
  echo "FAIL: zipalign"; exit 1
fi

echo "== ELF LOAD segment alignment"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
unzip -q -o "$APK" -d "$WORK"
[ -d "$WORK/lib" ] || { echo "no native libs"; exit 0; }
fail=0
for so in "$WORK"/lib/arm64-v8a/*.so "$WORK"/lib/x86_64/*.so; do
  [ -f "$so" ] || continue
  # Smallest Align value across LOAD program headers.
  dec=$("$READELF" -lW "$so" | awk '$1=="LOAD"{print $NF}' | while read -r a; do echo $((a)); done | sort -n | head -1)
  min=$(printf '0x%x' "$dec")
  abi=$(basename "$(dirname "$so")")
  if [ "$dec" -lt 16384 ]; then
    echo "FAIL $abi/$(basename "$so") align=$min"; fail=1
  else
    echo "ok   $abi/$(basename "$so") align=$min"
  fi
done
[ "$fail" -eq 0 ] && echo "OK: all 64-bit .so files support 16 KB pages" || { echo "FAIL: see above"; exit 1; }
