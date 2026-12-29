#!/usr/bin/env python3
"""Check that everything on disk is listed where a reader looks for it.

Three lists are kept by hand: the project table of the root `README.md`, the map
of the documentation in `docs/INDEX.md`, and the navigation of the site in
`docs/toc.yml`. The generator builds the catalogue of `examples/`
from the folders on disk; these three are not generated, so nothing
else would notice a use case, a guide or a decision record that none of them
names.

    python3 -I scripts/check-coverage.py

Exit 0 when every list is complete, 1 otherwise; every gap is printed as
`file: what is missing`.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent if HERE.name == "scripts" else HERE
EXAMPLES = ROOT / "examples"
DOCS = ROOT / "docs"

LINK = re.compile(r"\]\(([^)#\s]+)(?:#[^)]*)?\)")
HREF = re.compile(r"^\s*-?\s*href:\s*(\S+)\s*$", re.M)
COUNT = re.compile(r"\*\*(\d+)\*\* project")
USE_CASE = re.compile(r'^kind:\s*"use-case"', re.M)
VERDICTS = re.compile(r"^\|[\s*`]*verdict[\s*`]*\|[\s*`]*counted[\s*`]*\|", re.M | re.I)
TREE = re.compile(r'^(guide):\s*"([^"]+)"', re.M)


def shown(path: Path) -> str:
    try:
        return path.relative_to(ROOT).as_posix()
    except ValueError:
        return path.as_posix()


def main() -> int:
    problems: list[str] = []

    # 1. The project table of the root read-me: one row per project, and the count the prose states.
    readme = (ROOT / "README.md").read_text(encoding="utf-8")
    cases = sorted(p.parent for p in EXAMPLES.glob("*/*/usecase.yaml"))
    rows = [line for line in readme.splitlines() if line.startswith("|") and "examples/" in line]
    named = {m.group(1) for line in rows for m in [re.search(r"`(examples/[^`]+)`", line)] if m}
    for case in cases:
        rel = shown(case) + "/"
        if rel not in named:
            problems.append(f"README.md: no row of the project table names `{rel}`")
    for rel in sorted(named):
        if not (ROOT / rel / "usecase.yaml").is_file():
            problems.append(f"README.md: the project table names `{rel}`, which holds no usecase.yaml")
    stated = COUNT.search(readme)
    if stated is None:
        problems.append("README.md: the number of projects is not stated as `**N** project`")
    elif int(stated.group(1)) != len(cases):
        problems.append(
            f"README.md: the prose states {stated.group(1)} project(s) and the tree holds {len(cases)}"
        )

    # 2. The map of the documentation: every guide and every decision record is linked.
    index = (DOCS / "INDEX.md").read_text(encoding="utf-8")
    targets = LINK.findall(index)
    linked = {
        (DOCS / t).resolve()
        for t in targets
        if not t.startswith(("http://", "https://", "mailto:"))
    }
    guides = sorted(DOCS.glob("guides/*/README.md"))
    records = sorted(DOCS.glob("adr/ADR-*.md"))
    for page in guides + records:
        if page.resolve() not in linked:
            problems.append(f"docs/INDEX.md: no link to `{shown(page)}`")

    # 3. The navigation of the site: every page of `docs/` is an entry.
    toc = (DOCS / "toc.yml").read_text(encoding="utf-8")
    entries = {(DOCS / h.strip("'\"")).resolve() for h in HREF.findall(toc)}
    for page in sorted(DOCS.rglob("*.md")):
        if page.name == "guide.md":
            continue  # the generated assembly of a guide's chapters
        if page.resolve() not in entries:
            problems.append(f"docs/toc.yml: no entry for `{shown(page)}`")

    # 4. Every guide belongs to one project: a sheet names it.
    owned: dict[str, str] = {}
    for case in cases:
        sheet = (case / "usecase.yaml").read_text(encoding="utf-8")
        for key, value in TREE.findall(sheet):
            if value in owned:
                problems.append(f"{shown(case)}: its {key} `{value}` already belongs to {owned[value]}")
            owned.setdefault(value, shown(case))
            # A use case answers for its verdicts: its register publishes the table they are counted in.
            if USE_CASE.search(sheet) and not any(
                VERDICTS.search(page.read_text(encoding="utf-8"))
                for page in (ROOT / value).glob("[0-9][0-9]-*.md")
            ):
                problems.append(f"{value}: no `| Verdict | Counted |` table, which a use case needs")
    for page in guides:
        if shown(page.parent) not in owned:
            problems.append(f"{shown(page.parent)}: no `usecase.yaml` names it as its guide")

    for problem in problems:
        print(problem)
    print(
        f"coverage: {len(cases)} project(s), {len(guides)} guide(s), {len(records)} decision "
        f"record(s); {len(problems)} gap(s)."
    )
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
