#!/usr/bin/env bash
# Four independent boots share an isolated profile. Stop on any failed stage.
set -euo pipefail
project=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
logs=${1:?provide an evidence directory}
run=$(realpath "$(mktemp -d "$(mkdir -p "$logs" && realpath "$logs")/snack.XXXXXX")")
printf 'Logs: %s\n' "$run"
export XDG_DATA_HOME="$run/data" XDG_CONFIG_HOME="$run/config" XDG_CACHE_HOME="$run/cache"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_DATA_HOME/godot/app_userdata/Sneaky Maxun$project"
godot --headless --path "$project" --import > "$run/import.log" 2>&1
if grep -E '^(SCRIPT ERROR|ERROR:)' "$run/import.log"; then exit 1; fi
for stage in start pickup deliver resume; do
  timeout 30 godot --headless --path "$project" --script tests/r1_snack_probe.gd -- "$stage" |& tee "$run/$stage.log"
  if ! grep -q '^SNACK: ' "$run/$stage.log" || grep -qE '^(SCRIPT ERROR|ERROR:|SNACK FAIL:)' "$run/$stage.log"; then exit 1; fi
done
