#!/usr/bin/env python3
"""Recompute the numbers the prose states, where a rule can settle them.

Usage:
    python3 scripts/check-doc-claims.py [--file <path>]... [--quiet]

The prose of this repository states numbers: how many controls there are, how
many trials, captures, chapters, files, tools. A number in the prose is a
claim, and this script settles every claim it can settle from the tree:

    ok  <file>:<line>  <claim> = <value>
    FAIL  <file>:<line>  <claim>: stated <x>, computed <y>
    unchecked  <file>:<line>  <claim>

`ok` means the prose and the tree agree; `FAIL` means they do not, and the
script exits 1 on the first of them; `unchecked` means the number is a claim
that no script can settle from this repository -- a duration, a tenant figure,
a measurement taken on a date the text gives. A number the script
cannot check is printed, not skipped; `--quiet` prints how many there are. A
guide no rule reads is named in both modes.

What the script reads:

  * `docs/guides/teams/07-controls.md` -- the rows of the control register;
  * `docs/guides/teams/` -- the guide, its chapters and its captures;
  * `examples/01-teams/01-teams-bot/` -- the crew that runs;

and the prose it checks is `README.md`, `CLAUDE.md` and `docs/guides/teams/*.md`.
The generated `guide.md` is left out: its chapters are read instead.

    python3 scripts/check-doc-claims.py [--file <path>]... [--quiet]
"""

from __future__ import annotations

import json
import re
import sys
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent if HERE.name == "scripts" else HERE

GUIDE = ROOT / "docs" / "guides" / "teams"
EXAMPLE = ROOT / "examples" / "01-teams" / "01-teams-bot"

REGISTER = GUIDE / "07-controls.md"

USAGE = "usage: check-doc-claims.py [--file <path>]... [--quiet]"

# The ten families, in the order of the plan.
FAMILIES = ("P", "A", "B", "C", "S", "M", "E", "X", "T", "G")
# The words a quantity is written after. A number that is not followed by one of
# them is not a quantity: it is a date, a version, a reference or a step
# number, and the script says so in its summary.
COUNT_NOUNS = set(
    """
    account accounts agent agents application applications area areas attempt
    attempts branch branches build builds bytes capture captures call
    calls case cases catalogue chapter chapters check checks checkpoint
    checkpoints client clients column columns comment comments configuration
    control controls copy copies credential day days decision decisions defect
    defects device devices directory directories document documents entry
    entries error errors example examples experiment experiments export file
    files folder folders function functions group groups guard guards hour hours
    identifier identifiers image images implementation incident instruction
    instructions interface invocation iteration job key keys label label layer
    layers line lines log logs member members message messages method methods
    metric metrics minute minutes model models module modules month months
    name node nodes note notes object objects option options outcome output
    outputs page pages parameter parameters part parts patch path paths
    payload permission permissions person phase pipeline placeholder point
    points port proof proofs question questions reason reasons record records
    reference references report reports repository result results review row
    rows rule rules run runs sample samples scenario scenarios schedule scheme
    screenshot screenshots script scripts seat seats section series server
    service session setting settings shot slot source sources stage step steps
    story structure summary system table tables task tasks team tenant terminal
    test tests thread threads token tokens tool tools trace trial trials unit
    update usage user users value version warning week window word words
    worker workflow workflows write year
    """.split()
)
# The units a quantity is written in. A number followed by one of them is a
# measurement: a claim, and one no script can settle from this repository.
COUNT_UNITS = set(
    """
    s ms sec secs second seconds min mins minute minutes h hr hrs hour hours
    kb mb gb kbs mbs gbs px em rem bytes characters chars
    """.split()
)

# The prose the script reads.
DEFAULT_FILES = (
    "README.md",
    "CLAUDE.md",
    "docs/guides/teams/README.md",
    "docs/guides/teams/00-start-here.md",
    "docs/guides/teams/01-bot-in-teams.md",
    "docs/guides/teams/02-agent-tools-chat.md",
    "docs/guides/teams/03-crew-and-memory.md",
    "docs/guides/teams/04-test-report-and-limits.md",
    "docs/guides/teams/05-possible-uses.md",
    "docs/guides/teams/06-the-demo.md",
    "docs/guides/teams/07-controls.md",
)


# ── reading a Markdown table ─────────────────────────────────────────────────


def split_cells(raw: str) -> list[str]:
    """Split a table row on its bars, leaving `\\|` and code spans alone."""
    raw = raw.strip()
    cells: list[str] = []
    buf: list[str] = []
    in_code = False
    i = 0
    while i < len(raw):
        ch = raw[i]
        if ch == "\\" and i + 1 < len(raw) and raw[i + 1] in "|\\`":
            buf.append(raw[i + 1])
            i += 2
            continue
        if ch == "`":
            in_code = not in_code
        elif ch == "|" and not in_code:
            cells.append("".join(buf).strip())
            buf = []
            i += 1
            continue
        buf.append(ch)
        i += 1
    cells.append("".join(buf).strip())
    if cells and cells[0] == "":
        cells.pop(0)
    if cells and cells[-1] == "":
        cells.pop()
    return cells


def plain(cell: str) -> str:
    """A cell without its bold, its code marks and its spaces."""
    return cell.replace("*", "").replace("`", "").strip()


# ── the quantities of the tree ──────────────────────────────────────────────


def control_rows(text: str) -> list[dict]:
    """The rows of the register, with the classification they carry."""
    rows = []
    for number, line in enumerate(text.split("\n"), 1):
        match = re.match(r"^\| `([A-Z][A-Z0-9]*(?:-[A-Z0-9]+)*)` \|", line)
        if not match:
            continue
        cells = split_cells(line)
        if len(cells) != 6:
            continue
        identifier = match.group(1)
        source = identifier.split("-", 1)[0]
        family = identifier.split("-", 1)[1].split("-")[0] if source == "PLAN" else (
            "A" if source == "FICHE" else "B"
        )
        rows.append(
            {
                "line": number,
                "id": identifier,
                "source": source,
                "family": family,
                "verdict": plain(cells[4].split("(")[0]),
                "established": plain(cells[3].split("(")[0]),
                "counted": "not counted" not in cells[4],
            }
        )
    return rows


def crew_tools() -> list[str]:
    """The tools the assistant agent declares.

    The comments of the block are read as comments: a name written inside one
    is not a declared tool.
    """
    text = (EXAMPLE / "crew" / "crew.ork.ts").read_text(encoding="utf-8")
    match = re.search(r"\.tools\(\[(.*?)\]\)", text, re.S)
    if not match:
        return []
    block = re.sub(r"//[^\n]*", "", match.group(1))
    return re.findall(r'"([a-z_]+)"', block)


def calendar_tools() -> list[str]:
    """The tools the calendar MCP server exposes."""
    path = EXAMPLE / "host" / "mcp" / "calendar-server.py"
    if not path.is_file():
        return []
    text = path.read_text(encoding="utf-8")
    match = re.search(r"FUNCTIONS\s*=\s*\{(.*?)\}", text, re.S)
    if not match:
        return []
    return re.findall(r'"([a-z_]+)"\s*:', match.group(1))


def quantities() -> dict[str, int]:
    """Every quantity the tree holds, recomputed."""
    rows = control_rows(REGISTER.read_text(encoding="utf-8"))
    counted = [row for row in rows if row["counted"]]
    by_source = Counter(row["source"] for row in counted)
    by_family = Counter(row["family"] for row in counted)
    by_verdict = Counter(row["verdict"] for row in counted)
    by_established = Counter(row["established"] for row in counted)
    listed = Counter(row["source"] for row in rows)
    tools = crew_tools()
    calendar = calendar_tools()

    values = {
        "controls_counted": len(counted),
        "controls_extracted": len(rows),
        "plan_lines": listed["PLAN"],
        "sheet_lines": listed["FICHE"],
        "bot_lines": listed["BOT"],
        "plan_counted": by_source["PLAN"],
        "sheet_counted": by_source["FICHE"],
        "bot_counted": by_source["BOT"],
        "families": len(FAMILIES),
        "verdict_ok": by_verdict["OK"],
        "verdict_gap": by_verdict["gap"],
        "verdict_defect": by_verdict["defect"],
        "verdict_partial": by_verdict["in part"],
        "verdict_not_testable": by_verdict["not testable"],
        "verdict_already_there": by_verdict["already there"],
        "verdict_tool_to_write": by_verdict["a tool to write"],
        "verdict_not_a_test": by_verdict["—"],
        "established_run": by_established["run"],
        "established_run_offline": by_established["run offline"],
        "established_read": by_established["read"],
        "established_partly": by_established["partly"],
        "established_none": by_established["—"],
        "done": (
            by_established["run"] + by_established["run offline"]
            + by_established["read"] + by_established["partly"]
        ),
        "captures_guide": len(
            [p for p in (GUIDE / "images").iterdir() if p.is_file()]
        ),
        "crew_tools": len(tools),
        "crew_tools_calendar": len(calendar),
        "crew_tools_orkeon": len(tools) - len(calendar),
        "mount_points": len(
            json.loads((EXAMPLE / "mounts.json").read_text(encoding="utf-8"))["mounts"]
        ),
        "guide_chapters": len(
            [p for p in GUIDE.glob("[0-9][0-9]-*.md")]
        ),
    }
    for family in FAMILIES:
        values["family_" + family] = by_family[family]
    return values


# ── the claims of the prose ─────────────────────────────────────────────────
#
# A rule is a regex over the file, flattened to one line, the names of the
# quantities its groups must carry, and the label the claim is reported under.
# A quantity named None is a claim no script can settle: it is reported as
# `unchecked`.

RULES = (
    # the register and its sources
    ("the controls of the register", re.compile(r"# The (\d+) controls, one by one"),
     ("controls_counted",)),
    ("the controls of the register", re.compile(r"## The (\d+) controls, counted"),
     ("controls_counted",)),
    ("the controls of the register",
     re.compile(r"\| The (\d+) controls one by one, with the verdict on each \|"),
     ("controls_counted",)),
    ("the controls of the register",
     re.compile(r"\| Controls in the campaign's test plan \| \*\*(\d+)\*\* \|"),
     ("controls_counted",)),
    ("the controls of the register",
     re.compile(r"Every one of the (\d+) lines has now been read"), ("controls_counted",)),
    ("the controls of the register",
     re.compile(r"\*\*(\d+) of the (\d+) lines come from a plan"),
     ("plan_counted", "controls_counted")),
    ("the controls of the register",
     re.compile(r"(\d+) lines of which \*\*(\d+) come from a plan"),
     ("controls_counted", "plan_counted")),
    ("the controls of the register",
     re.compile(r"the bot's (\d+) lines are family"), ("bot_counted",)),
    ("the verdict of each line",
     re.compile(
         r"\| Verdict on each, read one by one \| \*\*(\d+)\*\* `OK` · \*\*(\d+)\*\* "
         r"`gap` · \*\*(\d+)\*\* `defect` · \*\*(\d+)\*\* `(?:partial|in part)` · \*\*(\d+)\*\* "
         r"`not testable` · \*\*(\d+)\*\* `already there` · \*\*(\d+)\*\* a tool to "
         r"write · \*\*(\d+)\*\* not a test \|"
     ),
     ("verdict_ok", "verdict_gap", "verdict_defect", "verdict_partial",
      "verdict_not_testable", "verdict_already_there", "verdict_tool_to_write",
      "verdict_not_a_test")),
    ("how each line was established",
     re.compile(
         r"\| How each was established \| \*\*(\d+)\*\* played against the real tenant · "
         r"\*\*(\d+)\*\* read in the code or the documentation · \*\*(\d+)\*\* half and "
         r"half · \*\*(\d+)\*\* not a test \|"
     ),
     ("established_run", "established_read", "established_partly", "established_none")),
    ("how each line was established",
     re.compile(
         r"\| How each was established \| \*\*(\d+)\*\* played against the real tenant · "
         r"\*\*(\d+)\*\* played offline, without reaching the tenant · "
         r"\*\*(\d+)\*\* read in the code or the documentation · \*\*(\d+)\*\* half and "
         r"half · \*\*(\d+)\*\* not a test \|"
     ),
     ("established_run", "established_run_offline", "established_read",
      "established_partly", "established_none")),
    ("how each line was established",
     re.compile(
         r"\*\*(\d+)\*\* run, \*\*(\d+)\*\* run offline, \*\*(\d+)\*\* read and "
         r"\*\*(\d+)\*\* half-read, out of (\d+) lines of which \*\*(\d+) come from a plan"
     ),
     ("established_run", "established_run_offline", "established_read",
      "established_partly", "controls_counted", "plan_counted")),
    ("the states of the test plan",
     re.compile(r"\| `done` \| (\d+) \|"), ("done",)),
    ("the states of the test plan",
     re.compile(r"\| `not testable` \| (\d+) \|"), ("verdict_not_testable",)),
    ("the ten families",
     re.compile(
         r"\((\d+) \+ (\d+) \+ (\d+) \+ (\d+) \+ (\d+) \+ (\d+) \+ (\d+) \+ (\d+) \+ "
         r"(\d+) \+ (\d+)\)"
     ),
     ("family_P", "family_A", "family_B", "family_C", "family_S", "family_M",
      "family_E", "family_X", "family_T", "family_G")),
    ("the counted total",
     re.compile(r"The counted total is \*\*(\d+)\*\*"), ("controls_counted",)),
    ("the arithmetic of the plan",
     re.compile(r"gives (\d+) \+ (\d+) \+ (\d+) = (\d+) and not (\d+)"),
     ("plan_counted", "sheet_counted", "bot_counted", "controls_counted",
      "controls_extracted")),
    ("the states that carry a line",
     re.compile(r"`already there` \((\d+) lines\) and `a tool to write` \((\d+)"),
     ("verdict_already_there", "verdict_tool_to_write")),
    # the tree
    ("the captures the guide cites",
     re.compile(r"\*\*(\d+)\*\* published in this folder"), ("captures_guide",)),
    ("the captures the guide cites",
     re.compile(r"(\w+) captures, and each one comes from"), ("captures_guide",)),
    ("the tools of the crew",
     re.compile(r"(\d+) Orkeon tools, the chat_\* ones included"), ("crew_tools_orkeon",)),
)

# The claims the script cannot settle: they are read, they are printed as
# `unchecked`, and no rule is bent to make them pass.
UNRESOLVED = (
    ("the tools of Orkeon's catalogue",
     re.compile(r"the \*\*eleven `chat_\*` tools\*\*"),),
    ("the tools of Orkeon's catalogue",
     re.compile(r"the eleven `chat_\*` tools returned"),),
    ("the graph permissions of the tenant",
     re.compile(r"\| Graph permissions \| \*\*(\d+)\*\*"),),
    ("the scenarios of the crew's bench",
     re.compile(r"\*\*(\d+) scenarios\*\*"),),
    ("the entries of the publication archive",
     re.compile(r"\((\d+) entries\)"),),
)

# The tables of the prose that carry counts: the header, the column the name of
# the row is in, and the columns the counts are in.
TABLE_RULES = (
    ("| List | Lines | Counted |", "source"),
    ("| Letter | Family | Counted |", "family"),
    ("| Verdict | Counted |", "verdict"),
    ("| How it is established | Counted |", "established"),
    ("| Verdict | Count | What it means |", "verdict"),
    ("| | Count |", "established"),
)


def table_expectations(kind: str, key: str, values: dict) -> dict[int, int] | None:
    """The counts a row of a table must carry, by column."""
    if kind == "source":
        if key == "total":
            return {
                1: values["controls_extracted"],
                2: values["controls_counted"],
            }
        for name in ("plan", "sheet", "bot"):
            if key == name:
                return {1: values[name + "_lines"], 2: values[name + "_counted"]}
        return None
    if kind == "family":
        if key == "":
            return {2: values["controls_counted"]}
        if key in FAMILIES:
            return {2: values["family_" + key]}
        return None
    if kind == "verdict":
        names = {
            "OK": "verdict_ok",
            "gap": "verdict_gap",
            "defect": "verdict_defect",
            "partial": "verdict_partial",
            "in part": "verdict_partial",
            "not testable": "verdict_not_testable",
            "already there": "verdict_already_there",
            "a tool to write": "verdict_tool_to_write",
            "—": "verdict_not_a_test",
        }
        for name in sorted(names, key=len, reverse=True):
            if starts_with(key, name):
                return {1: values[names[name]]}
        return None
    if kind == "established":
        names = {
            "run": "established_run",
            "run offline": "established_run_offline",
            "read": "established_read",
            "partly": "established_partly",
            "—": "established_none",
        }
        for name in sorted(names, key=len, reverse=True):
            if starts_with(key, name):
                return {1: values[names[name]]}
        return None
    return None


def starts_with(label: str, name: str) -> bool:
    """Whether a row is the one of `name`: the label may carry more after it."""
    if label == name:
        return True
    if not label.startswith(name):
        return False
    return not label[len(name)].isalpha()


def table_key(kind: str, cells: list[str]) -> str:
    """The name of the row a table holds."""
    text = plain(cells[0])
    if kind == "source":
        code = re.search(r"`([^`]+)`", cells[0])
        return {"PLAN": "plan", "FICHE": "sheet", "BOT": "bot"}.get(code.group(1), text) if code else text
    return text


def find_tables(lines: list[str]) -> list[tuple[int, list[list[str]], str]]:
    """Each table of the file, with the kind the script knows it by."""
    kinds = dict(TABLE_RULES)
    tables = []
    i = 0
    while i < len(lines):
        header = lines[i].strip()
        if header in kinds and i + 1 < len(lines) and re.match(r"^\|[-| ]*\|$", lines[i + 1]):
            body = []
            j = i
            while j < len(lines) and lines[j].strip().startswith("|"):
                body.append(split_cells(lines[j]))
                j += 1
            tables.append((i, body, kinds[header]))
            i = j
        else:
            i += 1
    return tables


# ── the text of a file ──────────────────────────────────────────────────────


def flatten(text: str) -> tuple[str, list[int]]:
    """The file on one line, and, for each character, its place in the file."""
    flat: list[str] = []
    origin: list[int] = []
    i = 0
    size = len(text)
    while i < size:
        if text[i].isspace():
            j = i
            while j < size and text[j].isspace():
                j += 1
            flat.append(" ")
            origin.append(i)
            i = j
            continue
        flat.append(text[i])
        origin.append(i)
        i += 1
    return "".join(flat), origin


def line_starts(text: str) -> list[int]:
    """Where each line of the file begins."""
    starts = [0]
    offset = 0
    for line in text.split("\n"):
        offset += len(line) + 1
        starts.append(offset)
    return starts[:-1]


def line_of(starts: list[int], offset: int) -> int:
    low, high = 0, len(starts) - 1
    while low < high:
        middle = (low + high + 1) // 2
        if starts[middle] <= offset:
            low = middle
        else:
            high = middle - 1
    return low + 1


# ── the scan ────────────────────────────────────────────────────────────────

NUMBER = re.compile(r"(?<![\w/.-])(\d+(?:[ ,]\d+)*)(?![\w/.,-])")
CODE = re.compile(r"`[^`]*`")
LINK = re.compile(r"\]\([^)]*\)")
# A product name that carries a number: it is not a quantity.
PRODUCT = re.compile(r"Microsoft 365(?: [A-Za-z]+)*")
# A number that is a reference, not a quantity.
REFERENCE = re.compile(
    r"(§|l\.|line|lines|step|steps|chapter|chapters|section|sections|part|parts|"
    r"table|tables|figure|figures|point|points|version|versions|no\.|number|page|"
    r"pages|appendix|annex|scenario|scenarios|week|weeks|month|months|year|years|"
    r"day|days|hour|hours|minute|minutes|second|seconds)\s*$",
    re.I,
)

# The numbers the prose writes in words.
WORDS = {
    "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7,
    "eight": 8, "nine": 9, "ten": 10, "eleven": 11, "twelve": 12,
    "thirteen": 13, "fourteen": 14, "fifteen": 15, "sixteen": 16,
    "seventeen": 17, "eighteen": 18, "nineteen": 19, "twenty": 20,
}


def as_number(text: str) -> int | None:
    """The number a claim carries, whether it is written in digits or in words."""
    token = text.strip()
    if token.isdigit():
        return int(token)
    return WORDS.get(token.lower())


def candidates(text: str) -> list[tuple[int, int, str, str]]:
    """The numbers of the prose that are quantities: (start, end, number, word)."""
    found = []
    in_fence = False
    offset = 0
    for line in text.split("\n"):
        stripped = line.strip()
        if stripped.startswith("```"):
            in_fence = not in_fence
            offset += len(line) + 1
            continue
        if in_fence:
            offset += len(line) + 1
            continue
        # a number inside a code span is an identifier, a path or a command
        masked = CODE.sub(lambda m: " " * len(m.group(0)), line)
        masked = LINK.sub(lambda m: " " * len(m.group(0)), masked)
        masked = PRODUCT.sub(lambda m: " " * len(m.group(0)), masked)
        for match in NUMBER.finditer(masked):
            token = match.group(1)
            if " " in token or "," in token:
                continue  # a thousands separator or a decimal, not a count
            if len(token) > 1 and token.startswith("0"):
                continue  # `02` is a chapter, a step or a date: a reference
            start, end = match.span(1)
            before = masked[:start]
            after = masked[end:]
            following = re.match(r"\s*([A-Za-z][A-Za-z'-]*)", after)
            if not following:
                continue
            word = following.group(1).lower()
            if word not in COUNT_NOUNS and word not in COUNT_UNITS:
                continue
            if REFERENCE.search(before):
                continue
            found.append((offset + start, offset + end, token, word))
        offset += len(line) + 1
    return found


# ── the run ─────────────────────────────────────────────────────────────────


def scan(path: Path, values: dict) -> list[tuple[str, int, str]]:
    """Every claim of a file: (state, line, text)."""
    text = path.read_text(encoding="utf-8")
    flat, origin = flatten(text)
    starts = line_starts(text)
    results: list[tuple[str, int, str]] = []
    covered: list[tuple[int, int]] = []

    def raw_span(span: tuple[int, int]) -> tuple[int, int]:
        """A span of the flattened file, as a span of the file itself."""
        return origin[span[0]], origin[span[1] - 1] + 1

    for label, pattern, names in RULES:
        for match in pattern.finditer(flat):
            groups = match.groups()
            if len(groups) != len(names):
                continue
            for index, (name, group) in enumerate(zip(names, groups)):
                span = match.span(index + 1)
                covered.append(raw_span(span))
                line = line_of(starts, origin[span[0]])
                stated = group.strip()
                if name is None:
                    results.append(("unchecked", line, "{0} = {1}".format(label, stated)))
                    continue
                value = values.get(name)
                if value is None:
                    raise SystemExit(
                        "rule '{0}' asks for an unknown quantity: {1}".format(label, name)
                    )
                number = as_number(stated)
                if number is None:
                    results.append(("unchecked", line, "{0} = {1}".format(label, stated)))
                elif number == value:
                    results.append(("ok", line, "{0} = {1}".format(label, value)))
                else:
                    results.append(
                        (
                            "FAIL",
                            line,
                            "{0}: stated {1}, computed {2}".format(label, stated, value),
                        )
                    )

    for label, pattern in UNRESOLVED:
        for match in pattern.finditer(flat):
            for index in range(1, len(match.groups()) + 1):
                span = match.span(index)
                covered.append(raw_span(span))
                line = line_of(starts, origin[span[0]])
                results.append(
                    ("unchecked", line, "{0} = {1}".format(label, match.group(index)))
                )

    lines = text.split("\n")
    for first, body, kind in find_tables(lines):
        for offset, cells in enumerate(body):
            if offset < 2:
                continue
            number = first + offset + 1
            key = table_key(kind, cells)
            wanted = table_expectations(kind, key, values)
            if wanted is None:
                continue
            for column, value in wanted.items():
                if column >= len(cells):
                    continue
                stated = plain(cells[column])
                if not stated.isdigit():
                    continue
                label = "{0} of the {1} table ({2})".format(key or "total", kind, key)
                if stated == str(value):
                    results.append(("ok", number, "{0} = {1}".format(label, value)))
                else:
                    results.append(
                        (
                            "FAIL",
                            number,
                            "{0}: stated {1}, computed {2}".format(label, stated, value),
                        )
                    )

    # the numbers of the prose that no rule settles
    for start, end, token, word in candidates(text):
        if any(start >= low and end <= high for low, high in covered):
            continue
        line = line_of(starts, start)
        results.append(
            ("unchecked", line, "a number of {0} = {1}".format(word, token))
        )
    return results


def without_rules() -> list[str]:
    """The guides on disk whose numbers no rule of this script reads.

    The rules above are written for one guide: another one is named, on every
    run, until its rules are written. It is not a failure, and it is never silent."""
    pages = ROOT.glob("docs/guides/*/README.md")
    return sorted(page.parent.relative_to(ROOT).as_posix()
                  for page in pages if page.parent != GUIDE)


def main(argv: list[str]) -> int:
    args = argv[1:]
    quiet = "--quiet" in args
    files = []
    rest = []
    index = 0
    while index < len(args):
        arg = args[index]
        if arg in ("-h", "--help"):
            print(__doc__.strip())
            print()
            print(USAGE)
            return 0
        if arg == "--quiet":
            quiet = True
        elif arg == "--file":
            index += 1
            if index >= len(args):
                print("--file needs a path", file=sys.stderr)
                print(USAGE, file=sys.stderr)
                return 2
            files.append(Path(args[index]))
        elif arg.startswith("--file="):
            files.append(Path(arg[len("--file="):]))
        else:
            rest.append(arg)
        index += 1
    if rest:
        print("unknown argument: " + rest[0], file=sys.stderr)
        print(USAGE, file=sys.stderr)
        return 2

    if not files:
        files = [ROOT / name for name in DEFAULT_FILES]

    missing = [path for path in files if not path.is_file()]
    if missing:
        for path in missing:
            print("not found: {0}".format(path), file=sys.stderr)
        return 2

    values = quantities()
    failures = 0
    unchecked = 0
    checked = 0
    for path in files:
        relative = path.relative_to(ROOT) if path.is_absolute() else path
        for state, line, message in scan(path, values):
            if state == "FAIL":
                failures += 1
            elif state == "unchecked":
                unchecked += 1
            else:
                checked += 1
            if not quiet or state == "FAIL":
                print("{0}  {1}:{2}  {3}".format(state, relative, line, message))

    print(
        "\n{0} claim(s) checked, {1} unchecked, {2} failure(s).".format(
            checked, unchecked, failures
        )
    )
    for folder in without_rules():
        print("no rule  {0}: its numbers are read by no rule of this script -- verify them by hand"
              .format(folder))
    if failures:
        print("a number the prose states and the tree does not carry: fix the prose or the tree.")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
