#!/usr/bin/env bash
set -euo pipefail
# Campaign TEAMS-01 — builds the PATCHED orkeon-host binary.
#
#   bash <your workshop>/host/rebuild.sh
#
# Run it ONCE, before step 17. Re-run it only if bin-patched/ has gone, or if Orkeon has moved.
# It takes about 4 minutes and needs the network and the .NET SDK 10.0.300 or later.
#
# WHY THIS PATCH EXISTS. Teams hands the bot the sender's Entra badge with every message.
# Orkeon compares that badge against the allow-list and then drops it: the crew is handed the
# text alone. The badge is lost at TWO places (ChatGateway.HandleAsync, then
# HostedConversation.PrepareAsync) and this patch carries it down to the crew.
#
# Without it, `memory` receives the question where it expects a badge, answers `valid: false`,
# and the crew answers WITHOUT memory — it still answers, its guard-rails say so. What stops
# working is the per-person memory of 03, and that is the whole subject of that document.
#
# Measured on 2026-12-16: this fix is in NO published release. v1.5.0 is the last one, and
# `main` (bdf6953, 2026-12-13) carries a ChatGateway.cs identical to v1.5.0's — `WithSender` is
# absent from both. There is no version to point at instead of this patch.
#
# The patch: PATCH-campaign-teams-01.patch, 4 files of src/hosting/Orkeon.Host/Gateway/.
# It applies on commit 30be071a — main's top on 2026-12-11.

HOST_DIR="$(cd "$(dirname "$0")" && pwd)"
PATCH_FILE="$HOST_DIR/PATCH-campaign-teams-01.patch"
DST="$HOST_DIR/bin-patched"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
COMMIT="30be071a"

die() { echo "ERROR: $*" >&2; exit 1; }

command -v git >/dev/null 2>&1 || die "git is missing."
command -v dotnet >/dev/null 2>&1 || die "dotnet is missing: the .NET SDK 10.0.300 or later is needed to build the host."
[ -f "$PATCH_FILE" ] || die "the patch is not there: $PATCH_FILE"

echo "1/4  Copying the Orkeon sources (commit $COMMIT)..."
git clone --quiet --filter=blob:none https://github.com/Orkeon/orkeon.git "$WORK" ||
  die "the Orkeon sources could not be cloned: check the network, then run this script again."
git -C "$WORK" checkout --quiet "$COMMIT" || die "commit $COMMIT is not there."

echo "2/4  Applying the patch..."
git -C "$WORK" apply --check "$PATCH_FILE" || die "the patch does not apply cleanly on $COMMIT."
git -C "$WORK" apply "$PATCH_FILE"

echo "3/4  Building (about 4 minutes)..."
rm -rf "$DST"
dotnet publish "$WORK/src/hosting/Orkeon.Host/Orkeon.Host.csproj" -c Release -o "$DST" 2>&1 | tail -4

echo "4/4  Checking..."
[ -x "$DST/orkeon-host" ] || die "no binary was produced."
"$DST/orkeon-host" --version

cat <<EOF

  Patched binary ready: $DST/orkeon-host

  Start the daemon with:
      bash $HOST_DIR/start.sh

EOF
