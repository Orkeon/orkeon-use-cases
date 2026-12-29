#!/usr/bin/env python3
"""Checks every relative link and every anchor of every Markdown file of the tree.

Usage:
    python3 scripts/check-links.py

Each defect is printed on one line: `file:line`, then the target, then the
cause, separated by an em dash. The exit code is 1 when there is a defect, 0
when there is none. The three causes:

    * the target does not exist,
    * no heading of the target file produces the `#anchor`,
    * the link escapes the repository.

The rules are the gate's own: the body of the `link-check` job of
`.github/workflows/link-check.yml`, which this script replaces.

What is read as a link:
    - inline links and images `[text](target)` / `![alt](target)`, and link
      definitions `[ref]: target`
    - a target given as `<...>`, and a title in double quotes after the target
    - `#fragment` against the target file's headings, slugged the way GitHub
      slugs them, plus explicit `<a name="...">` / `<a id="...">` anchors

What is skipped:
    - fenced code blocks and HTML comments: an illustrative path inside a
      fence is not a link
    - external URLs: a `http://` or `https://` target is never fetched, so the
      check does not go red when someone else's site is down

Not covered: a title in single quotes, a reference-style `[text][ref]` whose
definition is on another line (the definition itself is checked), redirects.

The files are the Markdown files on disk, except the ones git ignores: an
ignored file is not part of the repository, and `bin-patched/` and `_site/`
are build output that is never committed.
"""

from __future__ import annotations

import os
import re
import subprocess
import sys
from pathlib import Path
from urllib.parse import unquote

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent if HERE.name == "scripts" else HERE

FENCE = re.compile(r"^\s*(```|~~~)")
LINK = re.compile(r'!?\[[^\]]*\]\(\s*(<[^>]*>|[^)\s]+)(?:\s+"[^"]*")?\s*\)')
DEFINITION = re.compile(r"^\s{0,3}\[([^\]]+)\]:\s*(\S+)")
HEADING = re.compile(r"^\s{0,3}#{1,6}\s+(.*?)\s*#*\s*$")
EXPLICIT_ANCHOR = re.compile(r'<a\s+[^>]*\b(?:name|id)="([^"]+)"', re.I)

# Anything with a scheme, a protocol-relative target or a bare fragment
# handled on its own is not a relative path.
SKIP_SCHEME = ("http://", "https://", "mailto:", "tel:", "ftp://", "data:", "//")

USAGE = "usage: check-links.py [--help]"


def slug(text: str) -> str:
    """GitHub's heading slug: strip inline markup, lowercase, keep alphanumerics."""
    text = re.sub(r"`([^`]*)`", r"\1", text)
    text = re.sub(r"!?\[([^\]]*)\]\([^)]*\)", r"\1", text)
    text = re.sub(r"[*_~]", "", text).strip().lower()
    text = "".join(c for c in text if c.isalnum() or c in " -_")
    return text.replace(" ", "-")


def anchors_of(path: Path) -> set[str]:
    found: set[str] = set()
    try:
        text = path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return found
    for match in EXPLICIT_ANCHOR.finditer(text):
        found.add(match.group(1).lower())
    for line in text.splitlines():
        heading = HEADING.match(line)
        if heading:
            found.add(slug(heading.group(1)))
    return found


def lines_without_noise(text: str) -> list[tuple[int, str]]:
    """Drop fenced code blocks and HTML comments, keeping line numbers."""
    kept: list[tuple[int, str]] = []
    fenced = False
    in_comment = False
    for number, line in enumerate(text.splitlines(), 1):
        if FENCE.match(line):
            fenced = not fenced
            continue
        if fenced:
            continue
        if in_comment:
            if "-->" in line:
                line = line.split("-->", 1)[1]
                in_comment = False
            else:
                continue
        while "<!--" in line:
            before, _, rest = line.partition("<!--")
            if "-->" in rest:
                line = before + rest.split("-->", 1)[1]
            else:
                line = before
                in_comment = True
                break
        kept.append((number, line))
    return kept


def ignored(root: Path, paths: list[Path]) -> set[str]:
    """The paths git ignores, relative to root.

    No git, or no work tree: nothing is ignored, and the whole tree is read.
    """
    try:
        done = subprocess.run(
            ["git", "check-ignore", "-z", "--stdin"],
            input="".join(p.relative_to(root).as_posix() + "\0" for p in paths).encode(),
            cwd=root,
            capture_output=True,
        )
    except OSError:
        return set()
    if done.returncode not in (0, 1):
        return set()
    return {name for name in done.stdout.decode("utf-8", "replace").split("\0") if name}


def markdown_files(root: Path) -> list[Path]:
    """Every Markdown file under root, in path order, except what git ignores."""
    found: list[Path] = []
    for folder, dirs, names in os.walk(root):
        dirs[:] = sorted(name for name in dirs if name != ".git")
        found += [Path(folder, name) for name in names if name.lower().endswith(".md")]
    found.sort()
    skipped = ignored(root, found)
    return [path for path in found if path.relative_to(root).as_posix() not in skipped]


def main(argv: list[str]) -> int:
    args = argv[1:]
    if any(a in ("-h", "--help") for a in args):
        print(__doc__.strip())
        print()
        print(USAGE)
        return 0
    if args:
        print("unknown argument: " + args[0], file=sys.stderr)
        print(USAGE, file=sys.stderr)
        return 2

    files = markdown_files(ROOT)
    problems: list[tuple[str, int, str, str]] = []
    checked = 0
    anchor_cache: dict[str, set[str]] = {}

    for path in files:
        name = path.relative_to(ROOT).as_posix()
        targets: list[tuple[int, str]] = []
        for number, line in lines_without_noise(
            path.read_text(encoding="utf-8", errors="replace")
        ):
            for match in LINK.finditer(line):
                targets.append((number, match.group(1)))
            definition = DEFINITION.match(line)
            if definition:
                targets.append((number, definition.group(2)))

        for number, raw in targets:
            target = raw.strip()
            if target.startswith("<") and target.endswith(">"):
                target = target[1:-1]
            if not target or target == "#" or target.startswith(SKIP_SCHEME):
                continue

            checked += 1
            file_part, _, fragment = target.partition("#")
            file_part = unquote(file_part)

            if not file_part:
                resolved = path
            elif file_part.startswith("/"):
                resolved = (ROOT / file_part.lstrip("/")).resolve()
            else:
                resolved = (path.parent / file_part).resolve()

            try:
                relative = resolved.relative_to(ROOT)
            except ValueError:
                problems.append((name, number, target, "link escapes the repository"))
                continue

            if not resolved.exists():
                problems.append((name, number, target, "target does not exist"))
                continue

            if fragment and resolved.is_file() and resolved.suffix.lower() == ".md":
                key = str(resolved)
                if key not in anchor_cache:
                    anchor_cache[key] = anchors_of(resolved)
                if fragment.lower() not in anchor_cache[key]:
                    problems.append(
                        (
                            name,
                            number,
                            target,
                            "no anchor `#{0}` in {1}".format(fragment, relative.as_posix()),
                        )
                    )

    if problems:
        for name, number, target, cause in problems:
            print("{0}:{1}: {2} — {3}".format(name, number, target, cause))
        print(
            "{0} broken link(s) or anchor(s) in {1} Markdown file(s).".format(
                len(problems), len(files)
            )
        )
        return 1

    print(
        "Link check passed: {0} relative link(s) across {1} Markdown file(s).".format(
            checked, len(files)
        )
    )
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
