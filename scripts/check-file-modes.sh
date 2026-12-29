#!/usr/bin/env bash
#
# check-file-modes.sh - the executable bit of every script, read from the git index.
#
# Usage:
#   bash scripts/check-file-modes.sh
#
# Two candidate sets, the rule of CLAUDE.md and CONTRIBUTING.md: every tracked `*.sh`, and every
# tracked text file whose first line is a shebang - a `.py` meant to be run directly. Each one
# must be committed as `100755`. A script with no shebang, invoked only as `python script.py`,
# may stay `100644`; `*.cmd` is out of scope (a batch file's mode means nothing to cmd.exe), and
# a submodule or a symlink carries no executable bit of its own.
#
# The gate reads the INDEX (`git ls-files -s`), never the working tree: the index mode is the
# only thing a clone restores, and an NTFS mount reports every file executable, so a script
# committed as `100644` looks fine on the machine that introduces it and dies with `permission
# denied` on the first macOS or Linux clone. Fix an offender with
# `git update-index --chmod=+x <path>`, then commit the mode change.
#
# Exit 0 when every candidate is `100755`, 1 when one is not - each offender is then named with
# its mode - and 2 when there is no index to read.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

command -v git >/dev/null 2>&1 || {
  echo "check-file-modes.sh: git is required." >&2; exit 2; }
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || {
  echo "check-file-modes.sh: $ROOT is not inside a git work tree - the bit is read from the index." >&2
  exit 2; }

# Index modes, read once.
declare -A MODE
tracked=0
while IFS=$'\t' read -r meta path; do
  MODE["$path"]="${meta%% *}"
  tracked=$((tracked + 1))
done < <(git ls-files -s)
[[ $tracked -gt 0 ]] || {
  echo "check-file-modes.sh: the index lists no tracked file under $ROOT - run it in a clone." >&2
  exit 2; }

# The shebang candidates. `git grep -I` skips binaries, so no false positive on a stray 0x23
# 0x21; `-n` puts the line number second, and only line 1 counts. Exit 1 means no match at all.
set +e
SHEBANGS="$(git grep -I -n --no-color -e '^#!' -- .)"
status=$?
set -e
case "$status" in
  0) ;;
  1) SHEBANGS="" ;;
  *) echo "check-file-modes.sh: git grep failed (exit $status)." >&2; exit 2 ;;
esac

mapfile -t CANDIDATES < <(
  printf '%s\n' "$(git ls-files -- '*.sh')" \
    "$(awk -F: '$2 == 1 { sub(/^\.\//, "", $1); print $1 }' <<< "$SHEBANGS")" \
    | sed '/^$/d' | sort -u
)

offenders=""
for path in "${CANDIDATES[@]}"; do
  mode="${MODE[$path]:-}"
  case "$mode" in
    100755|160000|120000) continue ;;
    "") echo "check-file-modes.sh: $path is not in the index - cannot read its mode." >&2
       exit 2 ;;
  esac
  offenders+="  - $path (committed as $mode)"$'\n'
done

if [[ -n "$offenders" ]]; then
  echo "Shell/shebang scripts committed WITHOUT the executable bit (they fail on a macOS/Linux clone):" >&2
  printf '%s' "$offenders" >&2
  echo "Fix: git update-index --chmod=+x <path>   (then commit the mode change)" >&2
  exit 1
fi

echo "Executable-bit check passed: ${#CANDIDATES[@]} candidate(s), every tracked shell/shebang script is 100755."
