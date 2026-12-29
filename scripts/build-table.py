#!/usr/bin/env python3
"""Recompute the totals of every control register.

Usage:
    python3 scripts/build-table.py            # rewrite the totals in place
    python3 scripts/build-table.py --check    # write nothing; exit 1 if a total is stale

A control register is a chapter of a guide, `docs/guides/<slug>/<NN>-<name>.md`, that holds
rows of six cells, one per control:

    | `ID` | control | expected | how it is established | verdict | result |

The totals of its other tables are recomputed from those rows: by list, by family, by verdict and
by what establishes a line. This script **counts**, it never **decides**: a verdict is a human
reading. A row whose verdict says `not counted` is listed and left out of the totals.

Exit 0 when every total is right, 1 when `--check` finds a stale one or a register is malformed.
"""

from __future__ import annotations

import re
import sys
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent if HERE.name == "scripts" else HERE

ROW = re.compile(r"^\| `([A-Z][A-Z0-9]*(?:-[A-Z0-9]+)+)` \|")
CODE = re.compile(r"`([^`]+)`")
# The lists whose identifiers carry no family letter of their own.
FAMILY_OF_LIST = {"FICHE": "A", "BOT": "B"}

HEADERS = {
    "| List | Lines | Counted |": "list",
    "| Letter | Family | Counted |": "family",
    "| Verdict | Counted |": "verdict",
    "| How it is established | Counted |": "established",
}


def cells_of(line: str) -> list[str]:
    """The cells of a table row; an escaped bar, and one inside a code span, is text."""
    cells, buffer, in_code, previous = [], "", False, ""
    for char in line.strip().strip("|"):
        if char == "`":
            in_code = not in_code
        if char == "|" and not in_code and previous != "\\":
            cells.append(buffer.strip())
            buffer = ""
        else:
            buffer += char
        previous = char
    return [*cells, buffer.strip()]


def plain(cell: str) -> str:
    """A cell without its bold, its code marks and its note in brackets."""
    return cell.replace("*", "").replace("`", "").split("(")[0].strip()


def read_controls(lines: list[str], name: str, problems: list[str]) -> list[dict]:
    """The controls of a chapter, in order."""
    controls, seen = [], set()
    for number, line in enumerate(lines, 1):
        match = ROW.match(line)
        if not match:
            continue
        cells = cells_of(line)
        if len(cells) != 6:
            problems.append(f"{name}:{number}: {len(cells)} cells, 6 expected -- {match.group(1)}")
            continue
        if match.group(1) in seen:
            problems.append(f"{name}:{number}: {match.group(1)} is listed twice")
        seen.add(match.group(1))
        prefix, rest = match.group(1).split("-", 1)
        controls.append({
            "list": prefix,
            "family": FAMILY_OF_LIST.get(prefix, rest.split("-")[0]),
            "established": plain(cells[3]),
            "verdict": plain(cells[4]),
            "counted": "not counted" not in cells[4],
        })
    return controls


def rebuild(lines: list[str], controls: list[dict], name: str, problems: list[str]) -> list[str]:
    """The lines of the chapter, with every total recomputed."""
    counted = [control for control in controls if control["counted"]]
    out = list(lines)
    found = set()
    for first, line in enumerate(lines):
        kind = HEADERS.get(line.strip())
        if kind is None:
            continue
        found.add(kind)
        totals = Counter(control[kind] for control in counted)
        listed = Counter(control[kind] for control in controls)
        rows = set()
        for index in range(first + 2, len(lines)):
            if not lines[index].startswith("|"):
                break
            cells = cells_of(lines[index])
            code = CODE.search(cells[0]) if kind == "list" else None
            label = code.group(1) if code else plain(cells[0])
            if label in ("", "total"):
                values = [len(controls), len(counted)]
            else:
                rows.add(label)
                values = [listed[label], totals[label]]
            for column, value in zip((-2, -1), values):
                if column == -1 or kind == "list":
                    cells[column] = re.sub(r"\d+", str(value), cells[column])
            out[index] = "| " + " | ".join(cells) + " |" if cells[0] else "| | " + " | ".join(cells[1:]) + " |"
        for label in sorted(set(listed) - rows):
            problems.append(f"{name}:{first + 1}: the {kind} table has no row for {label!r}")
    if "verdict" not in found:
        problems.append(f"{name}: no `| Verdict | Counted |` table")
    return out


def main(argv: list[str]) -> int:
    # A Windows console is not UTF-8 by default, and a verdict may be a dash.
    sys.stdout.reconfigure(encoding="utf-8")
    args = argv[1:]
    if args not in ([], ["--check"]):
        print(__doc__.strip())
        return 0 if args in (["-h"], ["--help"]) else 2
    problems: list[str] = []
    stale = registers = total = 0
    for path in sorted((ROOT / "docs" / "guides").glob("*/[0-9][0-9]-*.md")):
        lines = path.read_text(encoding="utf-8").split("\n")
        if not any(ROW.match(line) for line in lines):
            continue
        name = path.relative_to(ROOT).as_posix()
        registers += 1
        controls = read_controls(lines, name, problems)
        total += len(controls)
        rebuilt = rebuild(lines, controls, name, problems)
        for number, (before, after) in enumerate(zip(lines, rebuilt), 1):
            if before != after:
                stale += 1
                print(f"{name}:{number}: {before}  ->  {after}")
        if rebuilt != lines and not args and not problems:
            path.write_text("\n".join(rebuilt), encoding="utf-8", newline="\n")
    for problem in problems:
        print(problem)
    print(f"build-table: {registers} register(s), {total} row(s), {stale} stale total(s), "
          f"{len(problems)} problem(s).")
    return 1 if problems or (stale and args) else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
