#!/usr/bin/env python3
"""Assemble docs/guides/<guide>/guide.md from the chapters that sit beside it.

The chapters are the source; the one-document guide is a build product and is
never hand-kept. Run it from anywhere:

    python3 -I scripts/build-guide.py           # write every assembly
    python3 -I scripts/build-guide.py --check   # write nothing; exit 1 if one is stale
    python3 -I scripts/build-guide.py --check docs/guides/teams   # one guide only

`-I` keeps the interpreter from importing a module sitting in the working
directory.

Every guide under `docs/guides/` is assembled the same way: its `README.md`
first, then every chapter whose name begins with two digits and a hyphen, in
name order. The numbering is the reading order, so a chapter added, renamed or
dropped is a change to the guide's folder and to the `--check` gate that follows
it — never to this script. `references.md` and `images/` are not chapters: they
are cited from the prose, never assembled.

Every heading is pushed down one level, so a chapter keeps its own hierarchy
inside the assembled document; the read-me's title becomes the document's title.
Links need no rewriting: the assembly lands in the folder its chapters live in,
so a link to a sibling chapter, to `images/`, or to `../../adr/` resolves exactly
as it did in the chapter.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent if HERE.name == "scripts" else HERE
GUIDES = ROOT / "docs" / "guides"

# A chapter is `NN-<name>.md`; anything else in the folder is not assembled.
CHAPTER_RE = re.compile(r"^\d\d-.*\.md$")

BANNER = (
    "<!-- DO NOT EDIT BY HAND — assembled from the chapters beside it by\n"
    "     scripts/build-guide.py. Rebuild with: python3 -I scripts/build-guide.py -->\n"
)

FENCES = ("```", "~~~")
USAGE = "usage: build-guide.py [--check] [--help] [guide-dir ...]"


def shown(path: Path) -> str:
    try:
        return path.relative_to(ROOT).as_posix()
    except ValueError:
        return path.as_posix()


def chapters(guide_dir: Path) -> list[str]:
    """The reading order of one guide: its read-me, then its numbered chapters."""
    if not (guide_dir / "README.md").is_file():
        raise SystemExit(f"guide without README.md: {shown(guide_dir)}")
    names = sorted(p.name for p in guide_dir.iterdir() if p.is_file() and CHAPTER_RE.match(p.name))
    if not names:
        raise SystemExit(f"guide without a chapter (NN-name.md): {shown(guide_dir)}")
    return ["README.md"] + names


def demote(text: str, first_heading_is_title: bool) -> str:
    """Push every heading down one level, leaving fenced code untouched.

    With first_heading_is_title, the first level-1 heading is left alone: it
    becomes the assembled document's own title.
    """
    out: list[str] = []
    fence: str | None = None
    title_taken = False
    for line in text.splitlines():
        stripped = line.lstrip()
        if fence is not None:
            if stripped.startswith(fence):
                fence = None
            out.append(line)
            continue
        opener = next((f for f in FENCES if stripped.startswith(f)), None)
        if opener is not None:
            fence = opener
            out.append(line)
            continue
        if line.startswith("#"):
            hashes = len(line) - len(line.lstrip("#"))
            rest = line[hashes:]
            # `#x` is not a heading; `#`, `# x` and `#\tx` are.
            if hashes <= 6 and rest[:1] in ("", " ", "\t"):
                if first_heading_is_title and hashes == 1 and not title_taken:
                    title_taken = True
                    out.append(line)
                    continue
                out.append("#" * min(hashes + 1, 6) + rest)
                continue
        out.append(line)
    return "\n".join(out)


def assemble(guide_dir: Path) -> tuple[str, int]:
    """The whole document, as it should be committed, and the files it is made of."""
    parts: list[str] = []
    names = chapters(guide_dir)
    for index, name in enumerate(names):
        body = (guide_dir / name).read_text(encoding="utf-8").strip("\n")
        parts.append(demote(body, first_heading_is_title=(index == 0)))
    return BANNER + "\n" + "\n\n---\n\n".join(parts) + "\n", len(names)


def first_difference(current: list[str], wanted: list[str]) -> str:
    for number, (was, now) in enumerate(zip(current, wanted), start=1):
        if was != now:
            return (
                "differs from the chapters at line {n}\n"
                "  committed: {was}\n"
                "  assembled: {now}".format(n=number, was=was[:120], now=now[:120])
            )
    return "has {a} line(s); the chapters assemble {b}".format(
        a=len(current), b=len(wanted)
    )


def targets(paths: list[str]) -> list[Path]:
    """The guides named on the command line, or every guide under `docs/guides/`."""
    if paths:
        return [Path(p).resolve() for p in paths]
    if not GUIDES.is_dir():
        return []
    return sorted(p for p in GUIDES.iterdir() if p.is_dir())


def main(argv: list[str]) -> int:
    args = argv[1:]
    if any(a in ("-h", "--help") for a in args):
        print(__doc__.strip())
        print()
        print(USAGE)
        return 0

    unknown = [a for a in args if a != "--check" and a.startswith("-")]
    if unknown:
        print("unknown argument: " + unknown[0], file=sys.stderr)
        print(USAGE, file=sys.stderr)
        return 2

    guides = targets([a for a in args if a != "--check"])
    if not guides:
        print("no guide under docs/guides — nothing to assemble.")
        return 0

    # Every guide is assembled before anything is written: a guide that fails
    # leaves every assembly on disk exactly as it was.
    built = [(guide, *assemble(guide)) for guide in guides]

    if "--check" not in args:
        for guide, wanted, count in built:
            out = guide / "guide.md"
            out.write_text(wanted, encoding="utf-8")
            print(
                "Wrote {path} — {files} file(s), {lines} line(s).".format(
                    path=shown(out), files=count, lines=len(wanted.splitlines())
                )
            )
        return 0

    stale = 0
    for guide, wanted, count in built:
        out = guide / "guide.md"
        rel = shown(out)
        if not out.is_file():
            print(
                "stale: {path} does not exist — run: python3 -I scripts/build-guide.py".format(
                    path=rel
                ),
                file=sys.stderr,
            )
            stale += 1
            continue
        current = out.read_text(encoding="utf-8")
        if current == wanted:
            print("{path} is up to date — {n} file(s).".format(path=rel, n=count))
            continue
        print(
            "stale: {path} {why}".format(
                path=rel, why=first_difference(current.splitlines(), wanted.splitlines())
            ),
            file=sys.stderr,
        )
        print("run: python3 -I scripts/build-guide.py", file=sys.stderr)
        stale += 1
    return 1 if stale else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
