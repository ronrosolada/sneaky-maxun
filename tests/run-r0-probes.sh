#!/usr/bin/env bash
set -euo pipefail
base=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
project=${2:-$(dirname -- "$base")}
logs=${1:?provide an absolute evidence output directory}
mkdir -p "$logs"
run=$(mktemp -d "$logs/r0.XXXXXX")
printf 'Logs: %s\n' "$run"
export XDG_CONFIG_HOME="$run/config" XDG_CACHE_HOME="$run/cache" XDG_DATA_HOME="$run/crash"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_DATA_HOME"
godot --headless --path "$project" --import > "$run/import.log" 2>&1
if grep -qE '^(SCRIPT ERROR|ERROR:)' "$run/import.log"; then exit 1; fi
cmd=(godot --headless --path "$project" --script "$base/r0_probe.gd" --)
status=0
run_case() {
  local label=$1 rc=0
  timeout 40 "${cmd[@]}" "$label" > "$run/$label.log" 2>&1 || rc=$?
  printf '%s: rc=%s\n' "$label" "$rc"
  if ((rc != 0)) || ! grep -q '^R0 PASS:' "$run/$label.log" || grep -qE '^(SCRIPT ERROR|ERROR:|R0 FAIL:)' "$run/$label.log"; then status=1; fi
  grep '^R0 ' "$run/$label.log" || true
}
run_case seed
# Pause return from the successful primary-to-old syscall, then SIGKILL
# the real writer while the staging file is present and primary is absent.
prof="$XDG_DATA_HOME/godot/app_userdata/Sneaky Maxun/profile.json"
python3 - "$prof" "$run" "${cmd[@]}" <<'PY'
import json, os, pathlib, signal, subprocess, sys, time
p, run = map(pathlib.Path, sys.argv[1:3]); trace = run / 'interrupted.strace'
with (run / 'interrupted.log').open('w') as out:
    with subprocess.Popen(['strace', '-qq', '-o', str(trace), '-e', 'trace=rename',
                           '-e', 'inject=rename:delay_exit=5s:when=1', *sys.argv[3:], 'interrupt'],
                          stdout=out, stderr=out, start_new_session=True) as writer:
        try:
            deadline = time.monotonic() + 15
            old, stage = p.with_suffix('.json.old'), p.with_suffix('.json.tmp')
            children = pathlib.Path(f'/proc/{writer.pid}/task/{writer.pid}/children')
            while writer.poll() is None and time.monotonic() < deadline:
                if old.exists() and stage.exists() and not p.exists():
                    (pid,) = map(int, children.read_text().split())
                    os.kill(pid, signal.SIGKILL)
                    break
                time.sleep(0.01)
            rc = writer.wait(timeout=10)
        finally:
            if writer.poll() is None:
                os.killpg(writer.pid, signal.SIGKILL)
print(f'interruption rc={rc}'); print(trace.read_text())
assert rc in (-signal.SIGKILL, 128 + signal.SIGKILL)
assert not p.exists() and json.loads(old.read_text())['tokens'] == 7
assert json.loads(stage.read_text())['tokens'] == 99
print('Boundary verified on disk: primary absent; old=7; staged=99')
PY
run_case recover
run_case recover-save
export XDG_DATA_HOME="$run/route"
mkdir -p "$XDG_DATA_HOME"
run_case enter-park
run_case resume-park
run_case resume-hub
export XDG_DATA_HOME="$run/future"
mkdir -p "$XDG_DATA_HOME"
run_case future-backup
exit "$status"
