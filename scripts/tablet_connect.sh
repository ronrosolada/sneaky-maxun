#!/usr/bin/env bash
# Reconnect to Maxine's tablet over wireless ADB.
#
# The tablet's ADB port rotates after every toggle and the session drops when
# an emulator/build hoggs the adb server, so resolve the live port by scanning
# instead of remembering it. Old port files are the usual source of "device not
# found" loops.
#
# Usage:  P=$(./scripts/tablet_connect.sh) || exit 1
#         adb -s "10.10.10.119:$P" shell ...
set -u
HOST="${TABLET_HOST:-10.10.10.119}"

adb start-server >/dev/null 2>&1 || true
# start-server returns before the daemon is answering. Racing it makes every
# probe below fail with "device not found" and burns all the retries, so block
# until the server actually responds.
for _ in $(seq 1 25); do
  adb version >/dev/null 2>&1 && break
  sleep 0.2
done

# Already connected? Reuse it.
for d in $(adb devices | awk '$2=="device"{print $1}'); do
  case "$d" in "$HOST":*) echo "${d##*:}"; exit 0;; esac
done

PORT=$(python3 - "$HOST" <<'PY'
import socket, sys, concurrent.futures
host = sys.argv[1]
def chk(p):
    # A busy adb server or a just-woken tablet needs more than a sniff; a
    # 0.2 s timeout reported "no port" while 46645 was in fact listening.
    s = socket.socket(); s.settimeout(0.8)
    try:
        s.connect((host, p)); return p
    except Exception: return None
    finally: s.close()
ports = list(range(30000, 55000))
found = []
with concurrent.futures.ThreadPoolExecutor(max_workers=1000) as ex:
    for r in ex.map(chk, ports):
        if r: found.append(r)
print(found[0] if found else "")
PY
)

# adbd sometimes accepts TCP before its handshake is ready, so a single
# `adb connect` can fail on a live port. Retry before giving up.
if [ -n "${PORT:-}" ]; then
  for _ in 1 2 3 4; do
    adb disconnect "$HOST:$PORT" >/dev/null 2>&1 || true
    adb connect "$HOST:$PORT" >/dev/null 2>&1 || true
    sleep 2
    if adb devices | awk '$2=="device"{print $1}' | grep -q "^$HOST:$PORT$"; then
      echo "$PORT"; exit 0
    fi
  done
fi

if [ -z "$PORT" ]; then
  echo "tablet $HOST not reachable" >&2
  exit 1
fi

adb connect "$HOST:$PORT" >/dev/null 2>&1
for _ in 1 2 3 4 5 6 7 8 9 10; do
  if adb devices | awk '{print $1}' | grep -qx "$HOST:$PORT"; then
    echo "$PORT"; exit 0
  fi
  sleep 1
done
echo "connected to $HOST:$PORT but device never came online" >&2
exit 1
