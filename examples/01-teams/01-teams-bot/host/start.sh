#!/usr/bin/env bash
set -euo pipefail
# Campaign TEAMS-01 — part B: starts everything needed, in order.
#
#   bash <your workshop>/host/start.sh
#
# 1. checks that the bot secret is in the environment ;
# 2. opens the public tunnel (cloudflared, free, no account) ;
# 3. starts the Orkeon daemon, which listens on localhost:3978 ;
# 4. prints the endpoint address to paste into the Teams portal.
#
# Ctrl-C stops both. The address changes on every start: copy it again.
#
# Options:
#   --no-tunnel     starts the daemon alone (the tunnel is already open elsewhere)
#   --port <n>      port the tunnel points at (default 3978). The daemon listens on the port of
#                   Orkeon:Host:Teams:Prefix in appsettings.json: the two must be the same.

HOST_DIR="$(cd "$(dirname "$0")" && pwd)"
PORT=3978
TUNNEL=1
# The logs and the tunnel's process id, in a folder only this user reads, and never committed.
RUN_DIR="$HOST_DIR/.run"
LOG_TUNNEL="$RUN_DIR/orkeon-teams-tunnel.log"
LOG_HOST="$RUN_DIR/orkeon-host.log"
PID_TUNNEL="$RUN_DIR/tunnel.pid"

while [ $# -gt 0 ]; do
  case "$1" in
    --no-tunnel) TUNNEL=0; shift ;;
    --port) PORT="${2:?--port expects a number}"; shift 2 ;;
    -h|--help) sed -n '3,21p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
done

die() { echo "ERROR: $*" >&2; exit 1; }

# --- 0. what has to be there before anything is touched ----------------------
# Checked here rather than further down: a missing binary or settings file must not kill a
# daemon that is already running.
[ -n "${ORKEON_TEAMS_APP_SECRET:-}" ] || die "ORKEON_TEAMS_APP_SECRET is empty or missing.
  Export it in the shell that runs this script, and in no file (01, step 12):
    export ORKEON_TEAMS_APP_SECRET='<the value you copied at step 11>'
  The author's container sets the same variable with a workshop command of its own; that
  command exists only there, and nothing in the crew depends on it."

# The PATCHED binary, never the one from the PATH: it alone carries the sender's badge down
# to the crew. Without it, `memory` receives the question where it expects a badge, answers
# `valid: false`, and the crew answers with no memory — it still answers (03, step 25).
HOST_BIN="$HOST_DIR/bin-patched/orkeon-host"
[ -x "$HOST_BIN" ] || die "the PATCHED binary is missing: $HOST_BIN
  Build it once (about 4 minutes; needs the .NET SDK 10.0.300 or later, and the network):
      bash $HOST_DIR/rebuild.sh
  Do NOT use orkeon-host from the PATH: it has no patch, and the per-person memory of 03
  would stop working."

[ -f "$HOST_DIR/appsettings.json" ] || die "the daemon settings file is missing: $HOST_DIR/appsettings.json
  Copy appsettings.example.json to appsettings.json and fill it in (01, step 16)."
grep -qE "\"Prefix\"[[:space:]]*:[[:space:]]*\"http://[^\"]*:${PORT}/" "$HOST_DIR/appsettings.json" ||
  die "Orkeon:Host:Teams:Prefix in $HOST_DIR/appsettings.json does not listen on port $PORT.
  The tunnel would point at nothing: set the same port in both places."
mkdir -p "$RUN_DIR" && chmod 700 "$RUN_DIR"

# --- 1. starting clean ------------------------------------------------
pkill -x orkeon-host 2>/dev/null || true
# Only the tunnel a previous run of this script opened: another cloudflared is not ours to stop.
if [ -f "$PID_TUNNEL" ]; then
  OLD="$(cat "$PID_TUNNEL")"
  if [ "$(ps -p "$OLD" -o comm= 2>/dev/null || true)" = cloudflared ]; then kill "$OLD" 2>/dev/null || true; fi
  rm -f "$PID_TUNNEL"
fi
sleep 1

CFD=""
cleanup() {
  echo
  echo "Stopping..."
  if [ -n "$CFD" ]; then kill "$CFD" 2>/dev/null || true; rm -f "$PID_TUNNEL"; fi
  pkill -x orkeon-host 2>/dev/null || true
}
trap cleanup EXIT INT TERM

# --- 2. the tunnel -------------------------------------------------------
URL=""
if [ "$TUNNEL" = 1 ]; then
  command -v cloudflared >/dev/null 2>&1 || die "cloudflared is missing.
  Install it from your package manager or from a release whose checksum you verify:
    https://github.com/cloudflare/cloudflared/releases"

  echo "Opening the tunnel..."
  : > "$LOG_TUNNEL"
  cloudflared tunnel --url "http://localhost:${PORT}" \
    --http-host-header "localhost:${PORT}" --no-autoupdate >"$LOG_TUNNEL" 2>&1 &
  CFD=$!
  echo "$CFD" > "$PID_TUNNEL"

  for _ in $(seq 1 60); do
    URL="$(grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' "$LOG_TUNNEL" | head -1 || true)"
    [ -n "$URL" ] && break
    kill -0 "$CFD" 2>/dev/null || die "cloudflared stopped. Log: $LOG_TUNNEL"
    sleep 1
  done
  [ -n "$URL" ] || die "no address obtained in 60 s. Log: $LOG_TUNNEL"
fi

# --- 3. the daemon --------------------------------------------------------
echo "Starting the Orkeon daemon (patched binary)..."
: > "$LOG_HOST"
"$HOST_BIN" --settings "$HOST_DIR/appsettings.json" >"$LOG_HOST" 2>&1 &

for _ in $(seq 1 30); do
  grep -q "The Teams channel listens on" "$LOG_HOST" 2>/dev/null && break
  grep -qiE "HostConfigurationException|refus|failed to start" "$LOG_HOST" 2>/dev/null && {
    echo "The daemon refused to start :" >&2
    grep -iE "refus|exception|failed" "$LOG_HOST" | tail -5 >&2
    exit 78
  }
  sleep 1
done

grep -q "The Teams channel listens on" "$LOG_HOST" || {
  echo "The daemon did not announce its listening within 30 s. Log: $LOG_HOST" >&2
  tail -15 "$LOG_HOST" >&2
  exit 1
}

# --- 4. what to paste -------------------------------------------
echo
if [ -n "$URL" ]; then
  cat <<EOF
  ================================================================
   ENDPOINT ADDRESS — to paste into the Teams portal

     ${URL}/api/messages

   https://dev.teams.microsoft.com/tools/bots
     -> Orkeon Host -> Configure -> Endpoint address
     -> Save

   Check that it answers (401 expected: the daemon refuses without a token) :
     curl -i -X POST -H 'Content-Type: application/json' -d '{}' ${URL}/api/messages

   WARNING: this address changes on every start of the script.
   If you restart it, paste the new address again into the portal.
  ================================================================
EOF
else
  echo "  The daemon listens on http://localhost:${PORT}/ (no tunnel requested)."
fi
echo
echo "  Daemon log: $LOG_HOST"
echo "  Ctrl-C to stop everything."
echo

wait
