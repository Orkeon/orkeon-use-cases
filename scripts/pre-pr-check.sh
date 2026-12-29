#!/usr/bin/env bash
#
# pre-pr-check.sh — the local sweep, run before a pull request is opened or updated.
#
# Usage:
#   bash scripts/pre-pr-check.sh                    # every check listed below
#   bash scripts/pre-pr-check.sh --schema <file>    # ... and the manifest example against that schema
#   bash scripts/pre-pr-check.sh --self-test        # the sweep's own rules, each against a planted defect
#
# One line per check: `ok`, `FAIL` or `note`. A FAIL line is followed by what the check printed,
# indented under it; the sweep exits 1 when a check failed. A note is not a failure: it names a
# check this machine cannot run, and is read against the tables of .github/pre-pr-checks.md.
#
# What is swept, in this order: each generator's `--check`, the checkers, `bash -n` on every
# tracked shell script, a compile check on every tracked Python file, and the secret scan when
# gitleaks is installed. Nothing here reaches the network: the manifest check needs Microsoft's
# schema, which the CI downloads and this sweep takes with --schema, and the secret scan is a
# note when gitleaks is not installed.
#
# The CI reads the git index and the history, and so does this sweep: the two syntax checks list
# tracked files, and a tree whose index lists none is a FAIL, never a silent pass.
#
# `--self-test` copies the tree into a scratch directory, makes a git index there, plants one
# defect per rule and requires the sweep to go red on it. A rule added after a CI refusal gets
# its case here, in the same pull request.
set -euo pipefail

SCHEMA=""
SELF_TEST=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --schema) [[ $# -ge 2 ]] || { echo "pre-pr-check.sh: --schema needs a file" >&2; exit 2; }
              SCHEMA="$2"; shift ;;
    --self-test) SELF_TEST=1 ;;
    -h|--help) sed -n '2,25p' "$0"; exit 0 ;;
    *) echo "pre-pr-check.sh: unknown argument: $1" >&2; exit 2 ;;
  esac
  shift
done
if [[ -n "$SCHEMA" ]]; then
  [[ -f "$SCHEMA" ]] || { echo "pre-pr-check.sh: no such schema file: $SCHEMA" >&2; exit 2; }
  SCHEMA="$(cd "$(dirname "$SCHEMA")" && pwd)/$(basename "$SCHEMA")"
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

FAILED=0
NOTES=0

# run <name> <command> [argument...] — one check of the sweep. What the command prints is the
# cause when it fails.
run() {
  local name="$1" output status first
  shift
  set +e
  output="$("$@" 2>&1)"
  status=$?
  set -e
  if [[ $status -eq 0 ]]; then
    first="$(sed -nE '/^(no rule|not read) /d; /./{p;q;}' <<< "$output")"
    printf 'ok    %s%s\n' "$name" "${first:+ — $first}"
    # What a checker says it does not read is shown, not hidden behind its first line.
    while IFS= read -r first; do
      note "$name" "$first"
    done < <(grep -E '^(no rule|not read) ' <<< "$output" || true)
    return 0
  fi
  printf 'FAIL  %s\n' "$name" >&2
  if [[ -n "$output" ]]; then
    sed 's/^/      /' <<< "$output" >&2
  else
    printf '      (no output; exit %d)\n' "$status" >&2
  fi
  FAILED=$((FAILED + 1))
}

note() {
  printf 'note  %s — %s\n' "$1" "$2"
  NOTES=$((NOTES + 1))
}

# `bash -n` parses without running: no script is executed by the sweep.
shell_syntax() {
  local scripts script message rc=0
  scripts="$(git ls-files -- '*.sh')" || return 1
  [[ -n "$scripts" ]] || {
    echo "git ls-files lists no tracked *.sh under $ROOT — the CI reads the index, not the working tree" >&2
    return 1
  }
  while IFS= read -r script; do
    if ! message="$(bash -n "$script" 2>&1)"; then
      echo "bash -n refuses $script" >&2
      [[ -z "$message" ]] || echo "$message" >&2
      rc=1
    fi
  done <<< "$scripts"
  [[ $rc -eq 0 ]] || return 1
  echo "every tracked *.sh parses ($(wc -l <<< "$scripts" | tr -d ' ') file(s))"
}

# Compiled in memory, as the CI does it: no `__pycache__` is written into the working tree.
python_syntax() {
  local files
  files="$(git ls-files -- '*.py')" || return 1
  [[ -n "$files" ]] || {
    echo "git ls-files lists no tracked *.py under $ROOT — the CI reads the index, not the working tree" >&2
    return 1
  }
  python3 -I - <<'PY'
import subprocess
import sys

files = subprocess.run(
    ["git", "ls-files", "-z", "*.py"], check=True, capture_output=True
).stdout.decode().split("\0")
files = [name for name in files if name]

problems = []
for name in files:
    with open(name, "rb") as handle:
        source = handle.read()
    try:
        compile(source, name, "exec")
    except SyntaxError as exc:
        problems.append(f"{name}:{exc.lineno}: {exc.msg}")

if problems:
    for line in problems:
        print(line, file=sys.stderr)
    sys.exit(1)
print(f"every tracked *.py compiles ({len(files)} file(s))")
PY
}

sweep() {
  local path name

  # Each generator's --check. The generators are the `scripts/build-*` and `scripts/generate-*`
  # files — the "Rebuilt by" column of the generated files table in CONTRIBUTING.md — so a generator
  # added there is swept the day it lands. A hand edit to a generated file is what turns a green
  # branch red.
  for path in scripts/build-* scripts/generate-*; do
    [[ -f "$path" ]] || continue
    name="$(basename "$path")"
    name="${name%.*}"
    case "$path" in
      *.py) run "$name" python3 -I "$path" --check ;;
      *.sh) run "$name" bash "$path" --check ;;
    esac
  done

  # The checkers.
  if [[ -n "$SCHEMA" ]]; then
    mapfile -t manifests < <(git ls-files 'examples/*/teams-app/manifest.example.json'
                             git grep -l '"manifestVersion"' -- 'docs/guides/*.md' ':!*/guide.md')
    run manifest          python3 -I scripts/check-manifest.py "${manifests[@]}" "$SCHEMA"
  else
    note manifest "not run — check-manifest.py needs Microsoft's schema; pass --schema <file> (the CI downloads it)"
  fi
  run link-check          python3 -I scripts/check-links.py
  run exec-bit            bash scripts/check-file-modes.sh
  run doc-claims          python3 -I scripts/check-doc-claims.py --quiet
  run coverage            python3 -I scripts/check-coverage.py
  run english             python3 -I scripts/check-english.py

  # The syntax of what is tracked.
  run shell-syntax        shell_syntax
  run python-syntax       python_syntax

  # The secret scan, over the history of the branch and not only the diff.
  if command -v gitleaks >/dev/null 2>&1; then
    run gitleaks          gitleaks git --config .gitleaks.toml --redact --no-banner --verbose .
  else
    note gitleaks "not run — gitleaks is not installed; the CI runs: gitleaks git --config .gitleaks.toml --redact --no-banner --verbose ."
  fi
}

# --self-test — the sweep against one planted defect per rule, in a scratch clone of the tree.
# The secret scan has no case: a planted secret would have to be committed, and a commit needs
# an identity this script has no business asking for.
self_test() {
  local work="$TMP/tree" saved="" path name

  mkdir -p "$work"
  cp -a "$ROOT/." "$work/"
  rm -rf "$work/.git"
  git -C "$work" init -q
  git -C "$work" add -A
  # NTFS keeps no executable bit, so `add` alone would record every script there as 100644: the
  # modes are taken from the index this sweep reads.
  while IFS= read -r -d '' path; do
    if [[ "$path" == 100755* && -f "$work/${path#*$'\t'}" ]]; then
      git -C "$work" update-index --chmod=+x -- "${path#*$'\t'}"
    fi
  done < <(git -C "$ROOT" ls-files -s -z)

  # expect <case> <check> [sweep argument...] — the sweep run in the scratch clone must FAIL
  # <check>; with `-` as the check, it must pass.
  expect() {
    local label="$1" check="$2" output status
    shift 2
    set +e
    output="$(cd "$work" && bash scripts/pre-pr-check.sh "$@" 2>&1)"
    status=$?
    set -e
    if [[ "$check" == "-" && $status -eq 0 ]] ||
       { [[ "$check" != "-" && $status -eq 1 ]] && grep -qx "FAIL  $check" <<< "$output"; }; then
      printf 'ok    %s\n' "$label"
      return 0
    fi
    printf 'FAIL  %s\n' "$label" >&2
    sed 's/^/      /' <<< "$output" >&2
    FAILED=$((FAILED + 1))
  }

  save()    { cp -p "$work/$1" "$TMP/saved"; saved="$1"; }
  restore() { cp -p "$TMP/saved" "$work/$saved"; }

  expect "baseline — an untouched scratch clone passes" -

  # A generator whose --check fails, and which succeeds when it is not given --check: the sweep
  # must pass the flag and must report the failure.
  for path in scripts/build-* scripts/generate-*; do
    [[ -f "$path" ]] || continue
    name="$(basename "$path")"
    name="${name%.*}"
    save "$path"
    case "$path" in
      *.py) printf '#!/usr/bin/env python3\nimport sys\nsys.exit(1 if "--check" in sys.argv[1:] else 0)\n' > "$work/$path" ;;
      *.sh) printf '#!/usr/bin/env bash\nfor arg in "$@"; do [[ "$arg" == "--check" ]] && exit 1; done\nexit 0\n' > "$work/$path" ;;
    esac
    expect "$name — a generator whose --check fails" "$name"
    restore
  done

  printf '{"required": ["self-test"]}\n' > "$TMP/self-test-schema.json"
  expect "manifest — a manifest the schema refuses" manifest --schema "$TMP/self-test-schema.json"

  save README.md
  printf '\n[self-test](self-test-missing.md)\n' >> "$work/$saved"
  expect "link-check — a relative link whose target does not exist" link-check
  restore

  save SUPPORT.md
  printf '\nCe fich''ier est vide.\n' >> "$work/$saved"
  expect "english — a French sentence in a text file" english
  restore

  save SUPPORT.md
  printf "\nRead l""'application first.\n" >> "$work/$saved"
  expect "english — a French elision with no accent" english
  restore

  mkdir -p "$work/docs/guides/self-test"
  printf '# Self-test\n' > "$work/docs/guides/self-test/README.md"
  expect "coverage — a guide no sheet names" coverage
  rm -r "$work/docs/guides/self-test"

  path="$(sed -n 's/^guide: *"\(.*\)"$/\1/p' "$work"/examples/*/*/usecase.yaml | head -n 1)"
  mkdir -p "$work/examples/01-teams/99-self-test"
  printf 'kind: "use-case"\nguide: "%s"\n' "$path" > "$work/examples/01-teams/99-self-test/usecase.yaml"
  expect "coverage — a guide two projects name" coverage
  rm -r "$work/examples/01-teams/99-self-test"

  git -C "$work" update-index --chmod=-x scripts/build-guide.py
  expect "exec-bit — a tracked shebang script committed as 100644" exec-bit
  git -C "$work" update-index --chmod=+x scripts/build-guide.py

  printf '#!/usr/bin/env bash\nif\n' > "$work/scripts/self-test-fixture.sh"
  chmod +x "$work/scripts/self-test-fixture.sh"
  git -C "$work" add scripts/self-test-fixture.sh
  expect "shell-syntax — a tracked *.sh that bash -n refuses" shell-syntax
  git -C "$work" rm -q -f scripts/self-test-fixture.sh

  printf 'def broken(:\n' > "$work/scripts/self-test-fixture.py"
  git -C "$work" add scripts/self-test-fixture.py
  expect "python-syntax — a tracked *.py that does not compile" python-syntax
  git -C "$work" rm -q -f scripts/self-test-fixture.py
}

if [[ "$SELF_TEST" == 1 ]]; then
  self_test
  printf 'self-test: %d FAIL\n' "$FAILED"
else
  sweep
  printf 'pre-pr-check: %d FAIL, %d note\n' "$FAILED" "$NOTES"
fi
[[ "$FAILED" -eq 0 ]] || exit 1
