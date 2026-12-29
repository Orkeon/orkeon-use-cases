#!/usr/bin/env bash
set -euo pipefail
# Campaign TEAMS-01 — restarts the DAEMON alone, leaving the tunnel open.
#
#   bash <your workshop>/host/restart-host.sh
#
# WHAT IT IS FOR. Changing a crew, a route or the allow-list requires re-reading
# appsettings.json — and therefore restarting the daemon. `start.sh` would ALSO kill the tunnel and
# the Teams address would change: it would have to be pasted again into the portal. This script only touches
# the daemon; cloudflared keeps pointing at localhost:3978, the address does not move.
#
# To be re-run every time appsettings.json changes.

HOST_DIR="$(cd "$(dirname "$0")" && pwd)"
RUN_DIR="$HOST_DIR/.run"
LOG="$RUN_DIR/orkeon-host.log"
mkdir -p "$RUN_DIR" && chmod 700 "$RUN_DIR"
BIN="$HOST_DIR/bin-patched/orkeon-host"

[ -x "$BIN" ] || {
  echo "ERROR: the PATCHED binary is missing: $BIN" >&2
  echo "  Rebuild it: bash $HOST_DIR/rebuild.sh" >&2
  exit 1
}
[ -n "${ORKEON_TEAMS_APP_SECRET:-}" ] || {
  echo "ERROR: ORKEON_TEAMS_APP_SECRET is empty or missing." >&2
  echo "  Export it in the shell that runs this script (01, step 12):" >&2
  echo "    export ORKEON_TEAMS_APP_SECRET='<the value you copied at step 11>'" >&2
  exit 1
}

# We keep the previous log: it is the proof of what happened before the switchover.
[ -f "$LOG" ] && cp -p "$LOG" "${LOG%.log}-before-restart.log"

echo "Stopping the daemon..."
pkill -x orkeon-host 2>/dev/null || true
# The daemon has its OWN exit delay — Orkeon:Host:ShutdownGracePeriod, 20 s in
# appsettings.json — and it takes it in full when a run has just finished. Waiting less than that
# made a perfectly normal stop fail: measurement of 2026-12-10, 40 x 0.25 s = 10 s, the daemon
# was still alive. We wait 45 s, then we insist.
for _ in $(seq 1 90); do
  pgrep -x orkeon-host >/dev/null || break
  sleep 0.5
done
if pgrep -x orkeon-host >/dev/null; then
  echo "The daemon does not exit on its own: we insist (SIGKILL)." >&2
  pkill -9 -x orkeon-host 2>/dev/null || true
  sleep 1
fi
if pgrep -x orkeon-host >/dev/null; then
  echo "ERROR: the daemon resists even SIGKILL." >&2
  exit 1
fi

echo "Starting the daemon (patched binary)..."
# The workshop root: `host/` is at the root (see 01-bot-in-teams.md). No absolute
# path here — the script must run on the reader's machine, not only where it was written.
cd "$(dirname "$HOST_DIR")"
: > "$LOG"
"$BIN" --settings "$HOST_DIR/appsettings.json" >"$LOG" 2>&1 &

for _ in $(seq 1 30); do
  grep -q "The Teams channel listens on" "$LOG" 2>/dev/null && break
  grep -qiE "HostConfigurationException|refus|failed to start" "$LOG" 2>/dev/null && {
    echo "The daemon refused to start :" >&2
    grep -iE "refus|exception|failed" "$LOG" | tail -5 >&2
    exit 78
  }
  sleep 1
done

grep -q "The Teams channel listens on" "$LOG" || {
  echo "ERROR: the daemon does not announce its listening within 30 s. Log: $LOG" >&2
  tail -15 "$LOG" >&2
  exit 1
}

echo "Daemon running (pid $(pgrep -x orkeon-host | head -1))."
if pgrep -x cloudflared >/dev/null; then
  echo "Tunnel: still open — the Teams address has not changed, nothing to paste again."
else
  echo "WARNING: no more tunnel. Restart: bash $HOST_DIR/start.sh"
fi
