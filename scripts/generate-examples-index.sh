#!/usr/bin/env bash
#
# generate-examples-index.sh — rebuild examples/INDEX.md and examples/usecases.json from the
# hand-written use-case sheets examples/<NN-category>/<MM-slug>/usecase.yaml.
#
# Usage:
#   bash scripts/generate-examples-index.sh           # regenerate both files
#   bash scripts/generate-examples-index.sh --check    # write nothing; exit 1 if either is stale
#
# THE RULE THAT MATTERS: A FAILING GENERATOR WRITES NOTHING.
# If an example folder carries no sheet, if a sheet breaks the format documented in
# examples/README.md ("The use-case sheet"), if a folder name does not follow <NN>-<slug>, if two
# use cases share an id, or if a path the register would cite is not on disk, this script prints
# every problem to stderr, leaves BOTH files on disk exactly as they were, and exits 1. It never
# writes a half-built catalogue.
#
# The hand-written sheet is the source and the catalogue is derived from it, never the reverse:
# examples/01-teams/01-teams-bot/usecase.yaml is written by a person, examples/INDEX.md and
# examples/usecases.json are built from it and from the folder names. Nobody edits the two derived
# files by hand.
#
# The repository's scripts are run from the repository root, but every path here is resolved from
# the script's own location, never from the caller's working directory.
#
# No second file: the sheet parser is a strict reader of the sheet's YAML subset, embedded below
# and run with `python3 -I`, so the generator needs no third-party module and no companion file.
# Both files are built in a scratch directory and moved into place only once every check has
# passed, so a reader never sees a torn or half-written catalogue.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
EXAMPLES="$ROOT/examples"
CHECK=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --check) CHECK=1 ;;
    --root)  EXAMPLES="$2"; shift ;;
    -h|--help) sed -n '2,25p' "$0"; exit 0 ;;
    *) echo "generate-examples-index.sh: unknown argument: $1" >&2; exit 2 ;;
  esac
  shift
done

command -v python3 >/dev/null 2>&1 || {
  echo "generate-examples-index.sh: python3 is required." >&2; exit 2; }
[[ -d "$EXAMPLES" ]] || {
  echo "generate-examples-index.sh: no examples tree at $EXAMPLES" >&2; exit 2; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Builds both files into $TMP. Prints one summary line on success; on any problem it prints the
# problems to stderr, writes nothing at all, and exits 1.
if ! SUMMARY="$(python3 -I - "$EXAMPLES" "$TMP" <<'PY'
"""Strict generator for examples/INDEX.md and examples/usecases.json.

Reads every example folder examples/<NN-category>/<MM-slug>/, validates its hand-written
usecase.yaml against the contract documented in examples/README.md ("The use-case sheet"), and
renders the two derived files. Any problem keeps both files unwritten: this repository makes the
whole generator fail closed, where the model it is drawn from still writes INDEX.md and refuses
only the manifest.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

EXAMPLES = Path(sys.argv[1]).resolve()
OUT = Path(sys.argv[2]).resolve()
REPO = EXAMPLES.parent

INDEX_NAME = "INDEX.md"
MANIFEST_NAME = "usecases.json"
SHEET_NAME = "usecase.yaml"

# The sheet contract (examples/README.md). Exactly these keys, all of them required; a key the
# contract does not name is a problem, never ignored. `title` and `problem` carry exactly the five
# language keys the format defines: this repository writes `en` and leaves the other four `""`.
SHEET_KEYS = ("kind", "title", "problem", "tags", "mounts", "importable", "guide")
TEXT_KEYS = ("title", "problem")
# The two kinds of project (ADR-003). A `use-case` carries a crew and a guide; an
# `example` carries code that runs and a README, and names a guide when it has one.
KINDS = ("use-case", "example")
# The two keys that name another tree, and the folder of the repository each one must be under.
TREES = {"guide": "docs/guides"}
LANGS = ("fr", "en", "es", "de", "zh-Hans")
INDEX_LANG = "en"

CATEGORY_RE = re.compile(r"^(\d{2})-([a-z0-9]+(?:-[a-z0-9]+)*)$")
SLUG_RE = re.compile(r"^(\d{2})-([a-z0-9]+(?:-[a-z0-9]+)*)$")
KEY_RE = re.compile(r"^(?P<key>[A-Za-z][A-Za-z0-9-]*):(?P<rest>.*)$")
ITEM_RE = re.compile(r"^-(?P<rest>.*)$")
TAG_RE = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")
MOUNT_RE = re.compile(
    r"^\./(?P<folder>[A-Za-z0-9][A-Za-z0-9._-]*):"
    r"(?P<root>/[A-Za-z0-9][A-Za-z0-9._-]*):(?P<access>ro|rw)$")
H1_RE = re.compile(r"^#\s+(?P<title>\S.*?)\s*$")
DECODER = json.JSONDecoder()

# The crew shapes the repository documents for an example, and the `format` value each one gives.
CREW_FILES = (("config.yaml", "yaml"), ("crew.ork.ts", "ork.ts"))


class Problem(Exception):
    """A problem with a file, at a line when one is known. Collected, never raised to the top."""

    def __init__(self, path, message, line=0):
        super().__init__(message)
        self.path = path
        self.message = message
        self.line = line


def shown(path):
    try:
        return Path(path).resolve().relative_to(REPO).as_posix()
    except ValueError:
        return str(path)


def indent(line):
    return len(line) - len(line.lstrip(" "))


def strip_comment(line):
    """Removes a trailing `#` comment, but only outside a quoted string and only where YAML
    starts one: at the beginning of the line, or after whitespace."""
    out = []
    quote = None
    for i, ch in enumerate(line):
        if quote is not None:
            out.append(ch)
            if ch == "\\" and i + 1 < len(line):
                out.append(line[i + 1])
                continue
            if ch == quote:
                quote = None
            continue
        if ch in "\"'":
            quote = ch
            out.append(ch)
            continue
        if ch == "#" and (i == 0 or line[i - 1] in " \t"):
            break
        out.append(ch)
    return "".join(out)


def decode(rest, where, lineno, problems):
    """The value after `key:` — a JSON scalar, string or flow list. Returns (value, found)."""
    text = rest.strip()
    if text == "":
        return None, False
    try:
        value, end = DECODER.raw_decode(text)
    except ValueError:
        problems.append(Problem(
            where, f"value is not a quoted string, a scalar or a flow list — {text!r}", lineno))
        return None, True
    tail = text[end:].strip()
    if tail:
        problems.append(Problem(where, f"trailing text after the value — {tail!r}", lineno))
    return value, True


def parse_sheet(path, problems):
    """The sheet's YAML subset, read strictly: top-level `key:` lines, a nested map of languages
    or a block list under a key, and JSON scalars elsewhere. Returns (data, line of each key)."""
    lines = path.read_text(encoding="utf-8").splitlines()
    data = {}
    at = {}
    i = 0
    while i < len(lines):
        raw = lines[i]
        lineno = i + 1
        line = strip_comment(raw)
        if not line.strip():
            i += 1
            continue
        if "\t" in raw:
            problems.append(Problem(path, "a tab — the sheet is indented with spaces only",
                                    lineno))
            i += 1
            continue
        if indent(raw) != 0:
            problems.append(Problem(path, "unexpected indentation: expected a top-level key",
                                    lineno))
            i += 1
            continue
        match = KEY_RE.match(line.strip())
        if not match:
            problems.append(Problem(path, f"not a `key:` line — {line.strip()!r}", lineno))
            i += 1
            continue
        key, rest = match.group("key"), match.group("rest")
        if key in data:
            problems.append(Problem(path, f"key `{key}` is given twice", lineno))
        # Everything more indented than the key belongs to it. A blank line does not end a block:
        # the next line at column 0 does.
        block = []
        j = i + 1
        while j < len(lines):
            body = strip_comment(lines[j])
            if not body.strip():
                j += 1
                continue
            if indent(lines[j]) == 0:
                break
            block.append((j + 1, body.strip()))
            j += 1
        i = j

        value, found = decode(rest, path, lineno, problems)
        if found:
            data[key] = value
            at[key] = lineno
            continue
        if not block:
            problems.append(Problem(path, f"key `{key}` has no value", lineno))
            data[key] = None
            at[key] = lineno
            continue
        if all(ITEM_RE.match(text) for _, text in block):
            items = []
            for bline, text in block:
                item, _ = decode(ITEM_RE.match(text).group("rest"), path, bline, problems)
                items.append(item)
            data[key] = items
        elif all(KEY_RE.match(text) for _, text in block):
            mapping = {}
            for bline, text in block:
                sub = KEY_RE.match(text)
                subkey = sub.group("key")
                if subkey in mapping:
                    problems.append(Problem(path, f"key `{key}.{subkey}` is given twice", bline))
                item, _ = decode(sub.group("rest"), path, bline, problems)
                mapping[subkey] = item
            data[key] = mapping
        else:
            problems.append(Problem(
                path, f"key `{key}`: a block must be all `- item` lines or all `subkey: value` "
                      "lines, never a mix", block[0][0]))
            data[key] = None
        at[key] = lineno
    return data, at


def check_texts(key, value, path, lineno, problems):
    """`title` and `problem`: exactly the five language keys the format defines. `en` is the one
    this repository writes and the one the catalogue reads, so an empty `en` is a problem; the
    other four stay `""` and are kept as they are."""
    if not isinstance(value, dict):
        problems.append(Problem(
            path, f"`{key}` must be a map of language -> text, one line per language", lineno))
        return None
    out = {}
    for lang in value:
        if lang not in LANGS:
            problems.append(Problem(
                path, f"`{key}`: unknown language {lang!r} — the format defines "
                      f"{', '.join(LANGS)}", lineno))
    for lang in LANGS:
        if lang not in value:
            problems.append(Problem(path, f"`{key}.{lang}` is missing — the format requires all "
                                          f"five languages", lineno))
            continue
        text = value[lang]
        if not isinstance(text, str):
            problems.append(Problem(path, f"`{key}.{lang}` is not a string", lineno))
            continue
        if lang == INDEX_LANG and not text.strip():
            problems.append(Problem(
                path, f"`{key}.{INDEX_LANG}` is empty — examples/INDEX.md is English and reads "
                      "it", lineno))
            continue
        out[lang] = text
    return out if len(out) == len(LANGS) else None


def check_tags(value, path, lineno, problems):
    """`tags`: English search identifiers, lowercase words joined by hyphens, each once. `[]` is
    a valid answer for a use case that carries none."""
    if not isinstance(value, list):
        problems.append(Problem(path, "`tags` must be a list of tags, `[]` when there are none",
                                lineno))
        return None
    out = []
    for tag in value:
        if not isinstance(tag, str) or not TAG_RE.match(tag):
            problems.append(Problem(
                path, f"`tags`: {tag!r} is not a kebab-case tag ([a-z0-9] and `-`)", lineno))
            continue
        if tag in out:
            problems.append(Problem(path, f"`tags`: {tag!r} is given twice", lineno))
            continue
        out.append(tag)
    return out


def check_mounts(value, folder, path, lineno, problems):
    """Each mount point is `./<folder>:/<root>:<ro|rw>`, and the folder it names must exist: the
    register cites it, so a path that is not on disk is a problem, not a footnote. `[]` is a valid
    answer for a use case that mounts nothing."""
    if not isinstance(value, list):
        problems.append(Problem(
            path, "`mounts` must be a list of mount points, `[]` when there are none", lineno))
        return None
    out = []
    for mount in value:
        if not isinstance(mount, str):
            problems.append(Problem(path, f"`mounts`: {mount!r} is not a string", lineno))
            continue
        match = MOUNT_RE.match(mount)
        if not match:
            problems.append(Problem(
                path, f"`mounts`: {mount!r} is not `./<folder>:/<root>:<ro|rw>`", lineno))
            continue
        target = folder / match.group("folder")
        if not target.is_dir():
            problems.append(Problem(
                path, f"`mounts`: {mount!r} names {match.group('folder')!r}, and there is no "
                      f"folder {shown(target)}", lineno))
            continue
        if mount in out:
            problems.append(Problem(path, f"`mounts`: {mount!r} is given twice", lineno))
            continue
        out.append(mount)
    # The sheet and mounts.json state the same mount points: two sources that disagree are a problem.
    mounts_json = folder / "mounts.json"
    if mounts_json.is_file():
        try:
            declared = json.loads(mounts_json.read_text(encoding="utf-8")).get("mounts") or []
            roots = {m.get("root") for m in declared if isinstance(m, dict)}
        except (ValueError, AttributeError):
            roots = None
        if roots is not None:
            sheet_roots = {m.split(":")[1] for m in out}
            if sheet_roots != roots:
                problems.append(Problem(
                    path, f"`mounts` names {sorted(sheet_roots)} and mounts.json names {sorted(roots)} "
                          "— the sheet and mounts.json must state the same mount points", lineno))
    return out


def check_tree(key, value, kind, path, lineno, problems):
    """`guide`: the folder, from the repository root, that belongs to this project.
    A use case must name one; an example leaves `""` when it has none. What is named exists."""
    if not isinstance(value, str):
        problems.append(Problem(path, f"`{key}` must be a string, `\"\"` when there is none", lineno))
        return None
    if value == "":
        if kind == "use-case":
            problems.append(Problem(
                path, f"`{key}` is empty — a use case carries a {key}; a project without one is "
                      "`kind: \"example\"`", lineno))
            return None
        return value
    if not re.match(rf"^{TREES[key]}/[a-z0-9]+(?:-[a-z0-9]+)*$", value):
        problems.append(Problem(
            path, f"`{key}`: {value!r} is not `{TREES[key]}/<slug>`", lineno))
        return None
    if not (REPO / value / "README.md").is_file():
        problems.append(Problem(path, f"`{key}`: there is no {value}/README.md", lineno))
        return None
    return value


def read_sheet(folder, problems):
    """The validated sheet of one example, or None when it cannot be trusted."""
    path = folder / SHEET_NAME
    if not path.is_file():
        problems.append(Problem(path, f"no {SHEET_NAME} — the sheet is the source of the index"))
        return None
    data, at = parse_sheet(path, problems)
    for key in data:
        if key not in SHEET_KEYS:
            problems.append(Problem(
                path, f"unknown key `{key}` — the sheet carries {', '.join(SHEET_KEYS)}",
                at.get(key, 0)))
    sheet = {}
    for key in SHEET_KEYS:
        if key not in data:
            problems.append(Problem(path, f"required key `{key}` is missing"))
    if "kind" in data:
        sheet["kind"] = data["kind"] if data["kind"] in KINDS else None
        if sheet["kind"] is None:
            problems.append(Problem(
                path, f"`kind` must be one of {', '.join(KINDS)}", at.get("kind", 0)))
    for key in TREES:
        if key in data:
            sheet[key] = check_tree(
                key, data[key], sheet.get("kind"), path, at.get(key, 0), problems)
    for key in TEXT_KEYS:
        if key in data:
            sheet[key] = check_texts(key, data[key], path, at.get(key, 0), problems)
    if "tags" in data:
        sheet["tags"] = check_tags(data["tags"], path, at.get("tags", 0), problems)
    if "mounts" in data:
        sheet["mounts"] = check_mounts(
            data["mounts"], folder, path, at.get("mounts", 0), problems)
    if "importable" in data:
        if not isinstance(data["importable"], bool):
            problems.append(Problem(
                path, "`importable` must be `true` or `false`", at.get("importable", 0)))
            sheet["importable"] = None
        else:
            sheet["importable"] = data["importable"]
    if any(sheet.get(key) is None for key in SHEET_KEYS):
        return None
    return sheet


def read_h1(path):
    if not path.is_file():
        return None
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        match = H1_RE.match(line)
        if match:
            return match.group("title")
    return None


def read_crew(folder, kind, problems):
    """The crew the project ships, as the `format` value the manifest carries. A use case must have
    one, in a documented shape. An example may be any code that runs: its format is then `other`."""
    crew = folder / "crew"
    if not crew.is_dir() and kind == "example":
        if any(found.is_file() and found.name not in (SHEET_NAME, "README.md", ".gitignore", ".gitkeep")
               for found in folder.rglob("*")):
            return "other"
        problems.append(Problem(folder, "nothing but a sheet and a README — an example carries code"))
        return None
    if not crew.is_dir():
        problems.append(Problem(crew, "no `crew/` folder — a use case must carry its crew"))
        return None
    for name, shape in CREW_FILES:
        if (crew / name).is_file():
            return shape
    problems.append(Problem(
        crew, "no `config.yaml` and no `crew.ork.ts` — a crew is one or the other"))
    return None


def sample_data(mounts, folder):
    """Whether the use case ships sample data in one of its folders: a file that is not a
    `.gitkeep`, in one of the folders the sheet mounts. Read from disk, never assumed."""
    for mount in mounts:
        match = MOUNT_RE.match(mount)
        for found in (folder / match.group("folder")).rglob("*"):
            if found.is_file() and found.name != ".gitkeep":
                return True
    return False


def carries(folder):
    """What the example folder holds, read from disk, in a fixed order."""
    facts = []
    packages = sorted(p.name for p in folder.glob("*-app") if p.is_dir())
    for name in ("mounts.json", "team.json", "settings.example.json", "host", *packages):
        target = folder / name
        if target.is_file():
            facts.append(f"`{name}`")
        elif target.is_dir():
            facts.append(f"`{name}/`")
    for name in ("run.sh", "run.cmd"):
        if (folder / name).is_file():
            facts.append(f"`{name}`")
    return facts


def ignored(paths):
    """The folders git ignores: what a run or a launcher leaves in the tree is no project. No git,
    or no work tree: nothing is ignored."""
    if not paths:
        return set()
    try:
        done = subprocess.run(
            ["git", "check-ignore", "-z", "--stdin"],
            input="".join(f"{path.relative_to(REPO).as_posix()}/\0" for path in paths).encode(),
            cwd=REPO, capture_output=True)
    except OSError:
        return set()
    return {name.rstrip("/") for name in done.stdout.decode("utf-8", "replace").split("\0") if name}


def folders(parent):
    """The folders of `parent` that can be a category or a project, in name order."""
    found = sorted(p for p in parent.iterdir() if p.is_dir() and not p.name.startswith("."))
    skipped = ignored(found)
    return [p for p in found if p.relative_to(REPO).as_posix() not in skipped]


def collect(problems):
    """Every example on disk, in category then slug order. A category folder that is not
    `NN-name`, or an example folder that is not `NN-slug`, is a problem: the folder name is the
    id, and the register cites it. Two examples sharing an id are a problem too — the folder name
    is the id, and it is unique across categories."""
    categories = []
    owners = {}
    for cat in folders(EXAMPLES):
        if not CATEGORY_RE.match(cat.name):
            problems.append(Problem(
                cat, f"category folder {cat.name!r} does not follow `NN-name` "
                     "(two digits, a hyphen, kebab-case)"))
            continue
        title = read_h1(cat / "README.md")
        if title is None:
            problems.append(Problem(
                cat / "README.md", "no README.md with a title — a category folder carries its own README.md"))
            continue
        examples = []
        for folder in folders(cat):
            slug = SLUG_RE.match(folder.name)
            if not slug:
                problems.append(Problem(
                    folder, f"example folder {folder.name!r} does not follow `NN-slug` "
                            "(two digits, a hyphen, kebab-case)"))
                continue
            where = f"{cat.name}/{folder.name}"
            if folder.name in owners:
                problems.append(Problem(
                    folder, f"id {folder.name!r} is already the id of {owners[folder.name]} — "
                            "the folder name is the id, unique across categories"))
            owners.setdefault(folder.name, where)
            readme = folder / "README.md"
            if not readme.is_file():
                problems.append(Problem(
                    readme, "no README.md — a use case nobody can read is not a use case"))
            sheet = read_sheet(folder, problems)
            shape = read_crew(folder, sheet["kind"] if sheet else None, problems)
            if sheet is None or shape is None:
                continue
            examples.append({
                "id": folder.name,
                "number": int(slug.group(1)),
                "category": cat.name,
                "format": shape,
                "sheet": sheet,
                "hasSampleData": sample_data(sheet["mounts"], folder),
                "hasReadme": readme.is_file(),
                "carries": carries(folder),
            })
        categories.append({"name": cat.name, "title": title, "examples": examples})
    return categories


def fmt_tags(tags):
    return " ".join(f"`{tag}`" for tag in tags) if tags else "—"


def fmt_mounts(mounts):
    return " · ".join(f"`{mount}`" for mount in mounts) if mounts else "—"


def render_index(categories):
    total = sum(len(cat["examples"]) for cat in categories)
    out = [
        "<!-- GENERATED FILE — DO NOT EDIT BY HAND. -->",
        "<!-- Regenerate with: bash scripts/generate-examples-index.sh -->",
        "",
        "# Orkeon use cases — catalogue",
        "",
        f"Generated index of the **{total}** project(s) shipped under `examples/`, in the "
        f"**{len(categories)}** category(ies) present on disk. Each row links to the project's "
        "folder and summarises the hand-written sheet `usecase.yaml` that sits in it.",
        "",
        "> This file is generated by `scripts/generate-examples-index.sh` from the use-case sheets.",
        "> Do not edit it by hand — run the script to refresh it. The sheet is the source; the",
        "> index is derived from it, never the reverse.",
        "",
        "## Categories",
        "",
        "| Category | Projects | Folder |",
        "|---|:--:|---|",
    ]
    for cat in categories:
        anchor = "#" + re.sub(r"[^a-z0-9 -]", "", cat["title"].lower()).replace(" ", "-")
        out.append(f"| [{cat['title']}]({anchor}) | {len(cat['examples'])} | "
                   f"[`{cat['name']}/`]({cat['name']}/) |")
    for cat in categories:
        out += [
            "",
            f"## {cat['title']}",
            "",
            f"Folder [`{cat['name']}/`]({cat['name']}/) · {len(cat['examples'])} project(s).",
            "",
            "| # | Project | Kind | Tags | Mounts | Importable |",
            "|--:|---|---|---|:--:|:--:|",
        ]
        for ex in cat["examples"]:
            sheet = ex["sheet"]
            path = f"{cat['name']}/{ex['id']}/"
            out.append(
                f"| {ex['number']} | [{sheet['title'][INDEX_LANG]}]({path}) | "
                f"{sheet['kind']} | {fmt_tags(sheet['tags'])} | {len(sheet['mounts'])} | "
                f"{'yes' if sheet['importable'] else 'no'} |")
        for ex in cat["examples"]:
            sheet = ex["sheet"]
            path = f"{cat['name']}/{ex['id']}/"
            out += [
                "",
                f"### `{ex['id']}` — {sheet['title'][INDEX_LANG]}",
                "",
                sheet["problem"][INDEX_LANG],
                "",
                f"- **Sheet.** [`{SHEET_NAME}`]({path}{SHEET_NAME})",
                f"- **Read-me.** [`README.md`]({path}README.md)",
            ]
            if ex["format"] != "other":
                out.append(f"- **Crew.** [`crew/`]({path}crew/) — `{ex['format']}`")
            for key in TREES:
                if sheet[key]:
                    out.append(f"- **{key.capitalize()}.** [`{sheet[key]}/`](../{sheet[key]}/README.md)")
            out.append(f"- **Mount points.** {fmt_mounts(sheet['mounts'])}")
            if ex["carries"]:
                out.append(f"- **Also carries.** {', '.join(ex['carries'])}")
    out += [
        "",
        "---",
        "",
        f"_Generated by `scripts/generate-examples-index.sh` from the use-case sheets present on "
        f"disk — {total} project(s) across {len(categories)} category(ies)._",
    ]
    return "\n".join(out) + "\n"


def render_manifest(categories):
    languages = sorted({lang for cat in categories for ex in cat["examples"]
                        for key in TEXT_KEYS for lang in ex["sheet"][key]})
    entries = []
    for cat in categories:
        for ex in cat["examples"]:
            sheet = ex["sheet"]
            entries.append({
                "id": ex["id"],
                "kind": sheet["kind"],
                "guide": sheet["guide"],
                "number": ex["number"],
                "category": cat["name"],
                "path": f"examples/{cat['name']}/{ex['id']}",
                "format": ex["format"],
                "title": sheet["title"],
                "problem": sheet["problem"],
                "tags": sheet["tags"],
                "mounts": sheet["mounts"],
                "importable": sheet["importable"],
                "hasReadme": ex["hasReadme"],
                "hasSampleData": ex["hasSampleData"],
                "carries": ex["carries"],
            })
    return {
        "$comment": "GENERATED FILE — DO NOT EDIT BY HAND. Built by "
                    "scripts/generate-examples-index.sh from the hand-written use-case sheets "
                    "examples/<NN-category>/<MM-slug>/usecase.yaml; regenerate with: "
                    "bash scripts/generate-examples-index.sh",
        "languages": languages,
        "useCases": entries,
    }


def main():
    problems = []
    categories = collect(problems)

    if problems:
        for problem in problems:
            where = shown(problem.path)
            at = f":{problem.line}" if problem.line else ""
            print(f"error: {where}{at}: {problem.message}", file=sys.stderr)
        print(f"error: {len(problems)} problem(s) — {INDEX_NAME} and {MANIFEST_NAME} are NOT "
              "written, and the copies on disk are left untouched.", file=sys.stderr)
        return 1

    index = render_index(categories)
    manifest = json.dumps(render_manifest(categories), ensure_ascii=False, indent=2,
                          sort_keys=True) + "\n"
    for name, text in ((INDEX_NAME, index), (MANIFEST_NAME, manifest)):
        (OUT / name).write_text(text, encoding="utf-8", newline="\n")

    total = sum(len(cat["examples"]) for cat in categories)
    print(f"{total} project(s) across {len(categories)} category(ies)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
PY
)"; then
  echo "generate-examples-index.sh: nothing was written — fix the problem(s) above and run it again." >&2
  exit 1
fi

if [[ "$CHECK" == 1 ]]; then
  STALE=0
  for name in INDEX.md usecases.json; do
    if ! cmp -s "$TMP/$name" "$EXAMPLES/$name"; then
      STALE=1
      echo "examples/$name is stale — run scripts/generate-examples-index.sh" >&2
    fi
  done
  [[ "$STALE" == 0 ]] || exit 1
  echo "examples/INDEX.md and examples/usecases.json are up to date — $SUMMARY."
  exit 0
fi

for name in INDEX.md usecases.json; do
  cmp -s "$TMP/$name" "$EXAMPLES/$name" || mv -f "$TMP/$name" "$EXAMPLES/$name"
done
echo "Wrote examples/INDEX.md and examples/usecases.json — $SUMMARY."
