#!/usr/bin/env bash
#
# generate-third-party-notices.sh — rebuild the inventory of THIRD-PARTY-NOTICES.md from the tree.
#
# Usage:
#   bash scripts/generate-third-party-notices.sh           # regenerate the inventory
#   bash scripts/generate-third-party-notices.sh --check    # write nothing; exit 1 if it is stale
#
# THE RULE THAT MATTERS: A FAILING GENERATOR WRITES NOTHING.
# If a required row matches no file on disk, if the typings carry no roll-up header, if the tree
# carries an image, a patch or a compiled library that no row covers, or if the file has
# no `## The inventory` section, this script prints every problem to stderr, leaves the file on
# disk exactly as it was, and exits 1. It never writes a half-built inventory.
#
# The tree is the source and the inventory is derived from it, never the reverse: the paths and
# the counts are read from the files on disk, and the origin of the typings is read from the
# header orkeon-update wrote in them. What the tree cannot tell — the kind, the origin and the
# licence of a capture — is stated in RULES below, one row each. A change that adds redistributed
# material adds a rule here, and the prose that names it in the file, in the same commit.
#
# Everything outside the `## The inventory` section is hand-written and is kept byte for byte:
# the sections above it and the sections below it are not this script's to touch.
#
# The repository's scripts are run from the repository root, but every path here is resolved from
# the script's own location, never from the caller's working directory.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NAME="THIRD-PARTY-NOTICES.md"
CHECK=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --check) CHECK=1 ;;
    -h|--help) sed -n '2,25p' "$0"; exit 0 ;;
    *) echo "generate-third-party-notices.sh: unknown argument: $1" >&2; exit 2 ;;
  esac
  shift
done

command -v python3 >/dev/null 2>&1 || {
  echo "generate-third-party-notices.sh: python3 is required." >&2; exit 2; }
[[ -f "$ROOT/$NAME" ]] || {
  echo "generate-third-party-notices.sh: no $NAME at $ROOT" >&2; exit 2; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Builds the file into $TMP. Prints one summary line on success; on any problem it prints the
# problems to stderr, writes nothing at all, and exits 1.
if ! SUMMARY="$(python3 -I - "$ROOT" "$TMP" <<'PY'
"""Strict generator for the inventory of THIRD-PARTY-NOTICES.md.

Reads the tree, derives every row of the inventory from the files on disk, and renders the
`## The inventory` section. Any problem keeps the file unwritten: the notices are never
half-built. Everything outside that section is hand-written and is copied through unchanged.
"""
import fnmatch
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(sys.argv[1]).resolve()
OUT = Path(sys.argv[2]).resolve()
FILE = "THIRD-PARTY-NOTICES.md"

HEADING = "## The inventory"
BANNER = (
    "<!-- GENERATED PART — DO NOT EDIT BY HAND. -->",
    "<!-- Regenerate with: bash scripts/generate-third-party-notices.sh -->",
)
INTRO = "Established by reading the tree."
COLUMNS = ("#", "Path", "Kind", "Count", "Origin", "Licence")
CLOSING = (
    "Everything else in this repository is this repository's own work under the MIT licence of",
    "[LICENSE.md](LICENSE.md).",
)

# The header orkeon-update writes in a rolled-up typings file, line 2 of it.
ROLLUP = re.compile(r"^//\s*Rolled up by orkeon-update from (\S+?)@([0-9a-f]{7,40}), (\S+)\s*$")


def plural(count, word):
    return "{0} {1}".format(count, word if count == 1 else word + "s")


def cell_paths(paths):
    """`dir/first.ext` · `second.ext` — the first in full, the others by name."""
    cells = ["`{0}`".format(paths[0])]
    cells += ["`{0}`".format(path.rsplit("/", 1)[-1]) for path in paths[1:]]
    return " · ".join(cells)


def cell_globs(paths):
    """`dir/*.ext` — one cell per folder the rule matches, in folder order."""
    groups = {}
    for path in paths:
        folder, _, name = path.rpartition("/")
        suffix = name[name.rfind("."):]
        groups[(folder, suffix)] = True
    return " · ".join("`{0}/*{1}`".format(folder, suffix) for folder, suffix in groups)


def typed_count(paths, problems):
    lines = sum(
        len((ROOT / path).read_text(encoding="utf-8", errors="replace").splitlines())
        for path in paths
    )
    return "{0}, {1}".format(plural(len(paths), "file"), plural(lines, "line"))


def typed_origin(paths, problems):
    """`rolled up from <repo>@<short hash>, <source>` — read from the header of each file."""
    origins = []
    for path in paths:
        found = None
        head = (ROOT / path).read_text(encoding="utf-8", errors="replace").splitlines()[:20]
        for line in head:
            match = ROLLUP.match(line)
            if match:
                found = "`{0}@{1}`, `{2}`".format(match.group(1), match.group(2)[:7], match.group(3))
                break
        if found is None:
            problems.append(
                "{0}: no `Rolled up by orkeon-update from <repo>@<hash>, <source>` line in the "
                "first 20 lines — the inventory cannot state where it comes from".format(path)
            )
            continue
        origins.append("rolled up from {0}".format(found))
    return "; ".join(origins)


def counted(paths, problems):
    return str(len(paths))


def one_file(paths, problems):
    return plural(len(paths), "file")


# The manifests an example may carry: they name dependencies, they do not contain them.
MANIFEST_NAMES = (
    "package.json", "package-lock.json", "yarn.lock", "pnpm-lock.yaml", "*.csproj", "*.fsproj",
    "packages.lock.json", "Directory.Packages.props", "requirements*.txt", "pyproject.toml",
    "poetry.lock", "uv.lock", "Cargo.toml", "Cargo.lock", "go.mod", "go.sum", "pom.xml",
    "Gemfile", "Gemfile.lock", "composer.json", "composer.lock",
)


def cell_manifests(paths):
    """Every manifest by its full path: two projects may both carry a `package.json`."""
    return " · ".join("`{0}`".format(path) for path in paths)


# One rule per row of the inventory, in the order of the rows. `match` selects the files of the
# row in the tree; `path`, `count` and `origin` are computed from them; `kind` and `licence` are
# what the tree cannot tell and are stated here.
RULES = (
    {
        "what": "the Orkeon typings",
        "match": re.compile(r"^examples/(?:.+/)?typings/orkeon\.d\.ts$"),
        "path": cell_paths,
        "kind": "TypeScript declarations, generated",
        "count": typed_count,
        "origin": typed_origin,
        "licence": "MIT, © 2024-2026 Orkeon Contributors",
    },
    {
        "what": "the figures of the guide",
        "match": re.compile(r"^docs/guides/[^/]+/images/[^/]+\.(?:webp|png|jpe?g|gif)$"),
        "path": cell_globs,
        "kind": "figures of the guide",
        "count": counted,
        "origin": "this repository's own captures, retouched: identifiers replaced, labels in English",
        "licence": "MIT for this repository's own contribution; the interfaces belong to their owners",
    },
    {
        "what": "the application icons",
        "match": re.compile(r"^examples/[^/]+/[^/]+/[^/]+-app/[^/]+\.png$"),
        "path": cell_paths,
        "kind": "application icons",
        "count": counted,
        "origin": "produced for this repository's application packages",
        "licence": "MIT",
    },
    {
        "what": "the host patch",
        "match": re.compile(r"^examples/[^/]+/[^/]+/host/[^/]+\.patch$"),
        "path": cell_paths,
        "kind": "unified diff",
        "count": one_file,
        "origin": "its context lines quote Orkeon's source",
        "licence": "MIT, © 2024-2026 Orkeon Contributors",
    },
    {
        "what": "the code of conduct",
        "match": re.compile(r"^CODE_OF_CONDUCT\.md$"),
        "path": cell_paths,
        "kind": "adapted text",
        "count": one_file,
        "origin": "Contributor Covenant 2.1, <https://www.contributor-covenant.org>",
        "licence": "CC BY 4.0",
    },
    {
        "what": "the images of a project",
        "optional": True,
        "match": re.compile(
            r"^examples/[^/]+/[^/]+/(?![^/]+-app/).+\.(?:webp|png|jpe?g|gif|ico)$"),
        "path": cell_globs,
        "kind": "images of a project",
        "count": counted,
        "origin": "stated in the README of the project that holds them",
        "licence": "MIT, unless that README says otherwise",
    },
    {
        "what": "the dependency manifests",
        "optional": True,
        "match": re.compile(
            r"^examples/(?:.+/)?(?:" + "|".join(fnmatch.translate(n).replace("(?s:", "(?:")
                                                .replace(r"\Z", "").replace(r"\z", "")
                                                for n in MANIFEST_NAMES) + r")$"),
        "path": cell_manifests,
        "kind": "dependency manifests and lock files",
        "count": counted,
        "origin": "name libraries the reader installs; none is copied here",
        "licence": "each library's own",
    },
)

# A compiled library is third-party code redistributed: it is refused, never listed in silence.
LIBRARY_NAMES = ("*.dll", "*.so", "*.dylib", "*.jar", "*.whl", "*.nupkg", "*.exe")
IMAGE_SUFFIXES = (".png", ".jpg", ".jpeg", ".gif", ".webp", ".ico")
PATCH_SUFFIXES = (".patch", ".diff")


def uncovered(path, problems):
    """A file no row covers that the inventory cannot pass over in silence."""
    name = path.rsplit("/", 1)[-1]
    if any(fnmatch.fnmatchcase(name, pattern) for pattern in LIBRARY_NAMES):
        problems.append(
            "{0}: a compiled library or program — this repository redistributes none; name it in "
            "a manifest, and let the reader install it".format(path)
        )
    elif path.lower().endswith(IMAGE_SUFFIXES):
        problems.append("{0}: an image no row of the inventory covers".format(path))
    elif path.lower().endswith(PATCH_SUFFIXES):
        problems.append("{0}: a patch no row of the inventory covers".format(path))


def ignored(root, paths):
    """The paths git ignores, relative to root. No git, or no work tree: nothing is ignored."""
    try:
        done = subprocess.run(
            ["git", "check-ignore", "-z", "--stdin"],
            input="".join(path + "\0" for path in paths).encode(),
            cwd=root,
            capture_output=True,
        )
    except OSError:
        return set()
    if done.returncode not in (0, 1):
        return set()
    return {name for name in done.stdout.decode("utf-8", "replace").split("\0") if name}


def tree_files(root):
    """Every file under root, relative and POSIX, in path order, except what git ignores."""
    found = []
    for folder, dirs, names in os.walk(root):
        dirs[:] = sorted(name for name in dirs if name != ".git")
        base = Path(folder).relative_to(root)
        found += [(base / name).as_posix() for name in names]
    found.sort()
    skipped = ignored(root, found)
    return [path for path in found if path not in skipped]


def render_section(rows):
    """The lines of the `## The inventory` section, heading included, closing line included."""
    out = [HEADING, "", *BANNER, "", INTRO, ""]
    out.append("| " + " | ".join(COLUMNS) + " |")
    out.append("|" + "|".join("---" for _ in COLUMNS) + "|")
    for number, row in enumerate(rows, 1):
        out.append("| {0} | {1} |".format(number, " | ".join(row)))
    out += ["", *CLOSING]
    return out


def replace_section(text, section, problems):
    """The file with its `## The inventory` section replaced; the rest is kept as it is.

    The section runs from its heading to the next `## ` heading. The blank lines that separate
    it from what follows belong to neither side and are kept with what follows.
    """
    lines = text.split("\n")
    starts = [number for number, line in enumerate(lines) if line == HEADING]
    if len(starts) != 1:
        problems.append(
            "{0}: expected one `{1}` heading, found {2}".format(FILE, HEADING, len(starts))
        )
        return None
    start = starts[0]
    end = next((n for n in range(start + 1, len(lines)) if lines[n].startswith("## ")), len(lines))
    last = max((n for n in range(start + 1, end) if lines[n].strip()), default=start)
    return "\n".join(lines[:start] + section + lines[last + 1:])


def main():
    problems = []
    text = (ROOT / FILE).read_text(encoding="utf-8")
    files = tree_files(ROOT)

    rows = []
    covered = set()
    for rule in RULES:
        paths = [path for path in files if rule["match"].match(path)]
        if not paths and rule.get("optional"):
            continue
        if not paths:
            problems.append(
                "no file on disk for {0} — the row is removed by hand, with the prose that "
                "names it".format(rule["what"])
            )
            continue
        covered.update(paths)
        origin = rule["origin"]
        rows.append((
            rule["path"](paths),
            rule["kind"],
            rule["count"](paths, problems),
            origin(paths, problems) if callable(origin) else origin,
            rule["licence"],
        ))
    for path in files:
        if path not in covered:
            uncovered(path, problems)

    rendered = replace_section(text, render_section(rows), problems) if not problems else None

    if problems:
        for problem in problems:
            print("error: " + problem, file=sys.stderr)
        print(
            "error: {0} problem(s) — {1} is NOT written, and the copy on disk is left "
            "untouched.".format(len(problems), FILE),
            file=sys.stderr,
        )
        return 1

    (OUT / FILE).write_text(rendered, encoding="utf-8", newline="\n")
    print("{0} row(s) from {1} file(s)".format(len(rows), len(covered)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
PY
)"; then
  echo "generate-third-party-notices.sh: nothing was written — fix the problem(s) above and run it again." >&2
  exit 1
fi

if [[ "$CHECK" == 1 ]]; then
  if ! cmp -s "$TMP/$NAME" "$ROOT/$NAME"; then
    echo "$NAME is stale — run scripts/generate-third-party-notices.sh" >&2
    diff -u "$ROOT/$NAME" "$TMP/$NAME" | sed -n '1,24p' >&2 || true
    exit 1
  fi
  echo "$NAME is up to date — $SUMMARY."
  exit 0
fi

if cmp -s "$TMP/$NAME" "$ROOT/$NAME"; then
  echo "$NAME is up to date — $SUMMARY."
else
  mv -f "$TMP/$NAME" "$ROOT/$NAME"
  echo "Wrote $NAME — $SUMMARY."
fi
