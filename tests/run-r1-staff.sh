#!/usr/bin/env bash
# Separate game boots, one synthetic continuity profile per scenario.
set -euo pipefail
project=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
logs=${1:?provide an evidence directory}
mode=${2:-candidate}
case "$mode" in candidate|control) ;; *) exit 2 ;; esac
mkdir -p "$logs"
run=$(mktemp -d "$(realpath "$logs")/staff.XXXXXX")
printf 'Logs: %s\n' "$run"
export XDG_DATA_HOME="$run/data" XDG_CONFIG_HOME="$run/config" XDG_CACHE_HOME="$run/cache"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
run_stage() {
  local name=$1 rc=0
  shift
  printf '%q ' "$@" | tee -a "$run/commands.log"; printf '\n' | tee -a "$run/commands.log"
  "$@" > "$run/$name.log" 2>&1 || rc=$?
  printf '%s\t%s\n' "$name" "$rc" | tee -a "$run/exits.tsv"
  if grep -E '^(ERROR:|SCRIPT ERROR)|leaked at exit' "$run/$name.log"; then return 2; fi
  return "$rc"
}
run_stage import godot --headless --path "$project" --import
stages=(locked offer first second return resume)
if [[ "$mode" == control ]]; then stages=(offer); fi
for stage in "${stages[@]}"; do
  rc=0
  run_stage "$stage" timeout 30 godot --headless --fixed-fps 60 --path "$project" --script tests/r1_staff_probe.gd -- "$stage" || rc=$?
  grep -E '^STAFF: [0-9]+/[0-9]+ passed$' "$run/$stage.log"
  if [[ "$mode" == control ]]; then
    if [[ "$rc" == 1 ]] && grep -Fx 'STAFF FAIL: available: Accept Boardwalk Safety Check' "$run/$stage.log"; then
      exit 1 # Expected red control; an unrelated failure has a different exit.
    fi
    exit 2
  fi
  [[ "$rc" == 0 ]] && ! grep -q '^STAFF FAIL:' "$run/$stage.log" || exit 1
done
