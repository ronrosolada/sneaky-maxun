#!/usr/bin/env bash
# Keep saves produced by real play across independent process boots.
set -euo pipefail
project=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
logs=${1:?provide an evidence directory}
mkdir -p "$logs"
run=$(mktemp -d "$(realpath "$logs")/play.XXXXXX")
printf 'Logs: %s\n' "$run"
export XDG_DATA_HOME="$run/data" XDG_CONFIG_HOME="$run/config" XDG_CACHE_HOME="$run/cache"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
for stage in import start pickup deliver registry verify_staff; do
  cmd=(timeout 90 godot --headless --fixed-fps 60 --path "$project")
  if [[ "$stage" == import ]]; then
    cmd+=(--import)
  else
    cmd+=(--script tests/r1_staff_playthrough.gd -- "$stage")
  fi
  printf '%q ' "${cmd[@]}" | tee -a "$run/commands.log"; printf '\n' | tee -a "$run/commands.log"
  rc=0; "${cmd[@]}" > "$run/$stage.log" 2>&1 || rc=$?
  printf '%s\t%s\n' "$stage" "$rc" | tee -a "$run/exits.tsv"
  [[ "$rc" == 0 ]] && ! grep -E '^(ERROR:|SCRIPT ERROR|PLAY FAIL:)|leaked at exit' "$run/$stage.log" || exit 1
  if [[ "$stage" != import ]]; then grep -E '^PLAY: [0-9]+/[0-9]+ passed$' "$run/$stage.log"; fi
done
