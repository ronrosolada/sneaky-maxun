#!/usr/bin/env bash
# Build the debug Android APK for Sneaky Maxun.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
OUT="build/sneaky-maxun.apk"
rm -f "$OUT" "$OUT.idsig"
godot --headless --path . --export-debug "Android" "$OUT"
if [[ ! -s "$OUT" ]]; then
  echo "ERROR: export produced no APK" >&2
  exit 1
fi
ls -lh "$OUT"