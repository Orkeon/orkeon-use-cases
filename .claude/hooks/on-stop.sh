#!/usr/bin/env bash
#
# on-stop.sh — runs the local sweep when a Claude Code session ends a turn having changed the tree.
#
# Usage (from .claude/settings.json, with the hook's JSON on stdin):
#   bash .claude/hooks/on-stop.sh start    # SessionStart: records the state of the tree
#   bash .claude/hooks/on-stop.sh stop     # Stop: sweeps if the tree is no longer in that state
#
# Exit 2 sends the session back to work with the failures on stderr; any other code lets it stop.
# After three corrections it gives up, says so, and stays silent until the tree changes again: a check
# that cannot pass does not hold a session. ORKEON_CHECK=off turns it off.
set -uo pipefail
[[ "${ORKEON_CHECK:-on}" == off ]] && exit 0

input="$(cat)"
root="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
git_dir="$(git -C "$root" rev-parse --absolute-git-dir)" || exit 0
session="$(grep -oE '"session_id" *: *"[A-Za-z0-9-]+"' <<< "$input" | head -n 1 | sed 's/.*"\([^"]*\)"$/\1/')"
state="$git_dir/claude-session-${session:-unknown}"

# The index, the unstaged changes and the untracked files. HEAD is left out: committing what was
# already swept is not a new change.
fingerprint() {
  {
    git -C "$root" ls-files -s
    git -C "$root" diff --no-ext-diff
    git -C "$root" ls-files -o --exclude-standard
    (cd "$root" && git ls-files -o --exclude-standard -z | xargs -0 -r git hash-object --)
  } 2>/dev/null | git hash-object --stdin
}

if [[ "${1:-stop}" == start ]]; then
  find "$git_dir" -maxdepth 1 -name 'claude-session-*' -mtime +14 -delete
  [[ -f "$state" ]] || fingerprint > "$state"
  exit 0
fi

current="$(fingerprint)"
[[ -f "$state" && "$current" == "$(cat "$state")" ]] && exit 0
# Given up on this very tree: nothing new to correct.
[[ -f "$state.gaveup" && "$current" == "$(cat "$state.gaveup")" ]] && exit 0
# Work still running in a subagent: the turn that collects it is the one to check.
grep -qE '"type" *: *"(subagent|workflow|teammate)"' <<< "$input" && exit 0

if report="$(bash "$root/scripts/pre-pr-check.sh" 2>&1)"; then
  printf '%s\n' "$current" > "$state"
  rm -f "$state.tries" "$state.gaveup"
  exit 0
fi

tries=1
grep -qE '"stop_hook_active" *: *true' <<< "$input" &&
  tries=$(($(cat "$state.tries" 2>/dev/null || echo 0) + 1))
echo "$tries" > "$state.tries"
if [[ $tries -gt 3 ]]; then
  rm -f "$state.tries"
  printf '%s\n' "$current" > "$state.gaveup"
  echo '{"systemMessage":"scripts/pre-pr-check.sh still fails after three corrections."}'
  exit 0
fi

{
  echo "scripts/pre-pr-check.sh failed (attempt $tries of 3). Find the cause and fix it; never weaken a check."
  echo "If the failure does not come from this session's work, say so and stop."
  # -a: a checker may print a byte that is not UTF-8, and grep would then hide the lines.
  grep -av '^ok ' <<< "$report" | tail -n 80
} >&2
exit 2
