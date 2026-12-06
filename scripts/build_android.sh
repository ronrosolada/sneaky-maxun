#!/usr/bin/env bash
# Build the debug Android APK for Sneaky Maxun.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
# Export filters do not stop editor scanning: keep screenshots and script
# backups out of Godot's resource importer and global class registry.
touch build/.gdignore
OUT="build/sneaky-maxun.apk"
# Generated art must match its source: shipping a stale sprite means the game is
# not what the repo says it is.
python3 tools/check_art_fresh.py
python3 -B tools/make_audio.py --check
rm -f "$OUT" "$OUT.idsig"
godot --headless --path . --export-debug "Android" "$OUT"
if [[ ! -s "$OUT" ]]; then
  echo "ERROR: export produced no APK" >&2
  exit 1
fi
ls -lh "$OUT"