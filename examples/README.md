# Examples

One folder per project, and the catalogue built from them. A project is an `example` or a `use-case`;
[CONTRIBUTING.md](../CONTRIBUTING.md#the-folder-contract) compares the two. Below, *use case* means
the demanding kind, and what is said of the sheet and the catalogue holds for both.

Two levels, always — the category, then the use case:

```
examples/
├── README.md                    this file
├── .gitignore                   what a run leaves behind, and never a commit
├── INDEX.md                     generated — the human catalogue
├── usecases.json                generated — the machine-readable manifest
├── usecases.golden.yaml         the golden queries that measure the catalogue search
├── run-example.sh  run-example.ps1              run one use case
├── test-all-examples.sh  test-all-examples.ps1  run them all
└── 01-teams/                    the category — the platform that is integrated
    ├── README.md
    └── 01-teams-bot/            the use case
        ├── usecase.yaml         the sheet, hand-written — the catalogue is built from it
        ├── README.md            what it does, and how to run it
        ├── crew/                the crew: `crew.ork.ts` (TypeScript) or `config.yaml` (YAML)
        ├── mounts.json          the mount points
        ├── team.json            the Studio card
        ├── run.sh  run.cmd      the launchers
        ├── settings.example.json  the settings file's template, with no key in it
        ├── teams-app/           the Microsoft Teams application package
        ├── host/                the host that talks to Teams: its patch, its launchers
        └── sales/ hr/ inbox/ deliverables/ journal/   the mount folders
```

The category folder is named after the platform the use cases integrate — `01-teams` is Microsoft
Teams. A use case folder is named `<NN>-<slug>`: its number, then a lowercase hyphenated name. The
folder name **is** the use case's id, and it must be unique across the whole tree.

## What a use case carries

| Path | Required | What it is |
|---|---|---|
| `usecase.yaml` | yes | the sheet: the hand-written half of its entry in `usecases.json` — see below |
| `README.md` | yes | what the use case does, and how to run it |
| `crew/` | for a use case | the crew — `crew.ork.ts` for a TypeScript crew, `config.yaml` with its `agents/` and `tasks/` for a YAML one |
| `mounts.json` | when the crew mounts anything | the mount points; the launchers, the Studio card and the mount folders are derived from it |
| `team.json` | with `mounts.json` | the Studio card |
| `run.sh` · `run.cmd` | with `mounts.json` | the launchers |
| `settings.example.json` | when the crew needs settings | the template of the settings file; it names the environment variable a key is read from, never the key |
| `host/` | when the use case runs behind a host | the host's patch, its settings example, its launchers |
| `<platform>-app/` | when the use case is an application | the application package: manifest example, icons, packaging — `teams-app/` for Teams |
| `<mount folder>/` | per `mounts.json` | the folder behind each virtual root of the crew |

`mounts.json` is the single source of the three files beside it: change a mount point there and
regenerate `team.json`, `run.sh` and `run.cmd`. The scaffolder that writes them, `orkeon-bench
scaffold <slug>`, runs in an Orkeon workshop and resolves the team under the workshop's `teams/`:
copy the use case to `<workshop>/teams/<slug>/`, run `orkeon-bench scaffold <slug>` there, and copy
the three files back. Two things are then written by hand, because the scaffolder does not write
them: `team.json` carries the use case's `name` and its `description`, and `run.sh` keeps the
`--allow-external-mounts` flag. Nothing else in the three files is edited by hand.

The `.gitignore` the scaffolder writes keeps out what the team leaves in its mount folders. A mount
folder that holds **sample data** the use case ships is tracked in full: that folder's lines are
removed from the file by hand, as the first use case's `.gitignore` shows.

## The use-case sheet (`usecase.yaml`)

Every use case carries one, beside its crew. It is the only hand-written half of its entry in
`usecases.json`: the generator joins it to what it derives from the folder and the crew, so a sheet
never repeats what the crew already says.

```yaml
# Use-case sheet: the hand-written fields of this use case in examples/usecases.json.
# Layout and rules: examples/README.md, "The use-case sheet (usecase.yaml)".
kind: "use-case"
title:
  fr: ""
  en: "Front desk assistant in Teams"
  es: ""
  de: ""
  zh-Hans: ""
problem:
  fr: ""
  en: "I want to ask my question in Teams and get an answer with figures"
  es: ""
  de: ""
  zh-Hans: ""
tags: ["microsoft-teams", "chat-bot"]
mounts:
  - "./sales:/sales:ro"
  - "./deliverables:/deliverables:rw"
importable: true
guide: "docs/guides/teams"
```

| Key | What it holds | Rule |
|---|---|---|
| `kind` | `"use-case"` or `"example"` | decides what the generator requires |
| `title` | the use case's name, in `fr`, `en`, `es`, `de` and `zh-Hans`, in that order | one line per language; the five keys are required by the format, and this repository writes `en` alone — the other four stay `""`, ADR-001 making every file here English |
| `problem` | the user's problem the use case solves — never the feature that solves it | one line per language, first person or imperative, no jargon; written for `en`, `""` elsewhere, as `title` |
| `tags` | English search identifiers, never displayed | lowercase words joined by hyphens, each once; `[]` when none |
| `mounts` | the folders the use case needs, relative to its own folder: `./<folder>:<virtual root>:ro\|rw` | the same list as `mounts.json`; `[]` when it needs none |
| `importable` | whether the use case can become a team as it is | `false` when the crew imports a module the use case does not carry, and for an example without a crew |
| `guide` | the folder of its guide, `docs/guides/<slug>` | required for a use case; `""` for an example that has none |

**The sheet is a strict subset of YAML**, so a script reads it without a YAML library: keys at column
0 in the order above, entries indented by exactly two spaces, no tabs; every text a
`"double-quoted"` string on one line (JSON escapes: `\"`, `\\`); lists written `[...]` or as
`- "item"` lines; `true` or `false`; `#` comments anywhere.

## The catalogue, and what generates it

Two files at the root of this tree are **generated, and never edited by hand**:

| File | What it is |
|---|---|
| `INDEX.md` | the human catalogue: every use case, grouped by its category, with its title, its format, the files it carries and the mount points it declares |
| `usecases.json` | the machine-readable manifest: what the catalogue search embeds, and what the checks read |

`scripts/generate-examples-index.sh` writes both from the sheets and the folder names, and takes
`--check`: it writes nothing and exits non-zero when either file is stale. It writes **neither file
at all** when it finds a problem — a use case without a sheet, a sheet that breaks the format, an id
two use cases share, a tag repeated — and prints why. A broken sheet leaves the catalogue exactly as
it was, so a mistake is never published as a fact.

Both are build products: a hand edit is lost at the next run, and `--check` reports a stale one. Run
the generator after any change to a sheet or to a use case folder — never edit the two files.

Each entry of `usecases.json` carries the sheet's keys plus what the generator derives:

| Field | Read from |
|---|---|
| `kind` · `title` · `problem` · `tags` · `mounts` · `importable` · `guide` | the sheet, verbatim |
| `id` | the folder name — numbers repeat across categories, so the folder name is the id |
| `number` | the leading number of the folder name — `01-teams-bot` is `1` |
| `category` | the parent folder — `01-teams` |
| `path` | the use case's folder, from the repository root |
| `format` | `yaml` for a `config.yaml` crew, `ork.ts` for a TypeScript one, `other` for an example without a crew |
| `hasReadme` | whether the folder carries a `README.md` |
| `hasSampleData` | whether the use case ships sample data in one of its mount folders |
| `carries` | the files the folder actually holds, checked one by one |

**Five fields this catalogue does not carry, and does not claim.** The process a crew declares, its
agent and task counts, the distinct tool names its agents reference, whether one of those tools reaches
the internet, and the third-party keys they read. The model derives them from a
`// orkeon-example: {…}` header written inside its TypeScript crews;
`examples/01-teams/01-teams-bot/crew/crew.ork.ts` carries no such header, so nothing here reads one.
**The header and the parser go in together, or neither goes in** — a catalogue announcing counts nobody
computed is worse than one that stays silent about them.

## Adding a use case

For an `example`, steps 3 and 6 are free: put the code where its own tools expect it.

1. Choose the category folder: the platform or the subject. Create one only when no existing category
   covers it, and give it the next free `NN-` prefix and a README.
2. Create `examples/<NN-category>/<NN>-<slug>/`.
3. Put a crew in `crew/` — a TypeScript `crew.ork.ts`, or a YAML `config.yaml` with its `agents/` and
   `tasks/`.
4. Write `usecase.yaml`, modelled on a sibling's sheet.
5. Write `README.md`, with the command that runs the use case and what it needs before that command
   works.
6. Add what the crew needs to run: `mounts.json` and the files derived from it, its mount folders,
   its settings example, and — when it is hosted or is an application — `host/` and `teams-app/`.
7. Run `bash scripts/generate-examples-index.sh`.
8. Commit the folder **and** the regenerated catalogue together.

A use case brings its guide, `docs/guides/<slug>/`, in the same pull request, and its sheet names it.

## Running a use case

From the use case's own folder, through its launchers:

```sh
cd examples/01-teams/01-teams-bot
./run.sh --validate        # loads the crew and resolves its tools, with no model call
./run.sh -v 2              # a real run
```

`--validate` is the first thing to try after any change: it answers before any model call, so a tool
name that does not resolve is found in a second, not in a paid run.

From the root of this tree, `run-example.sh <category>/<use-case>` runs one project and
`test-all-examples.sh` runs them all, both with their PowerShell twins beside them. Both run crews: an
`example` without a crew is started as its own README says.

## Language

Everything committed here is written in English: the READMEs, the comments, the identifiers, the
tags, the file names, and the sheet's `title` and `problem`. The sheet carries five language keys
because the format defines them; `en` is written and the other four stay `""`. The decision and its
reason are `docs/adr/ADR-001-english-only.md`.
