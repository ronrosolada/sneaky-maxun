#!/usr/bin/env bash
# Run the three probe stages in separate Godot processes against one isolated save.
set -euo pipefail
project=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
logs=${1:?provide an evidence directory}
mkdir -p "$logs"
run=$(mktemp -d "$logs/r1.XXXXXX")
run=$(realpath "$run")
printf 'Logs: %s\n' "$run"
export XDG_DATA_HOME="$run/data" XDG_CONFIG_HOME="$run/config" XDG_CACHE_HOME="$run/cache"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_DATA_HOME"
# Godot 4.7.2's editor profiler tries to put the absolute project path below user://.
mkdir -p "$XDG_DATA_HOME/godot/app_userdata/Sneaky Maxun$project"
godot --headless --path "$project" --import > "$run/import.log" 2>&1
if grep -E '^(SCRIPT ERROR|ERROR:)' "$run/import.log"; then exit 1; fi
for stage in start deliver resume; do
  timeout 30 godot --headless --path "$project" --script tests/r1_picnic_probe.gd -- "$stage" |& tee "$run/$stage.log"
  if ! grep -q '^R1: ' "$run/$stage.log" || grep -qE '^(SCRIPT ERROR|ERROR:|R1 FAIL:)' "$run/$stage.log"; then exit 1; fi
done
