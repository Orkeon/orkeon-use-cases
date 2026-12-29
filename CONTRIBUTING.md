# Contributing to Orkeon use cases

This repository publishes use cases of [Orkeon](https://github.com/Orkeon/orkeon): a crew that runs,
the guide that takes a reader to it, and a verdict on each control that was played. Contributions are
welcome, and they are of four kinds:

| You bring | It goes to |
|---|---|
| **a new use case** — a crew integrated with a platform | `examples/<NN-category>/<MM-slug>/` and a guide under `docs/guides/` |
| **a correction** — a step that no longer works, a link that moved, a wrong count | the file that carries it |
| **a fix to the tooling** | `scripts/` |
| **a report** — a bug in a crew, or a gap between what a guide says and what the binary does | an issue, or a pull request |

Thank you for considering it. Everything below is what a change is expected to respect.

## Code of Conduct

This project is governed by the [Code of Conduct](CODE_OF_CONDUCT.md). By taking part, you agree to
abide by it. Report unacceptable behaviour through the address that file names.

## The folder contract

Every project lives at `examples/<NN-category>/<MM-slug>/`. Its sheet, `usecase.yaml`, says which of
the two kinds it is ([ADR-003](docs/adr/ADR-003-two-kinds-of-project.md)):

| | `kind: "example"` | `kind: "use-case"` |
|---|---|---|
| Purpose | show how something is done | prove that something works on a real platform |
| `usecase.yaml` and `README.md` | required | required |
| Code | anything that runs | a crew, in `crew/` |
| Guide, `docs/guides/<slug>/` | optional | required |
| Control register, a chapter of the guide | optional | required |
| May claim a measured result | no | yes, in its register |

- **`<NN-category>`** is the platform or the subject the projects share, two digits and a lowercase
  hyphenated slug: `01-teams`. A second Teams project is `examples/01-teams/02-<slug>/`, not a second
  category.
- **`<MM-slug>`** is the project itself. The number orders the projects inside their category and is
  never reused.
- **The folder name is the id**, unique across the tree. A launcher reads the settings file that
  carries the folder's own name: rename both together.
- **The sheet names the guide**, by its path from the root. It may have another name than the folder:
  `docs/guides/teams/` belongs to `01-teams-bot`. Two projects never share one:
  `scripts/check-coverage.py` refuses it.

An example that grows a guide and a register becomes a use case by changing one key.

### What a use case must carry

`examples/README.md` is the reference for this, kept beside the tree it describes; the sheet's own
keys and the fields the generator derives from them are listed there. In short:

| Path | What it is | Written by |
|---|---|---|
| `usecase.yaml` | **the sheet**: kind, title, one-paragraph problem, tags, mounts, whether the crew is importable elsewhere, guide | hand |
| `README.md` | what it does and how to run it — short, it points at the guide rather than repeating it | hand |
| `crew/` | the crew Orkeon runs: `crew.ork.ts` or `config.yaml` + `agents/` + `tasks/`, and its tools. `tsconfig.json` and `typings/` sit beside `crew/` | hand |
| `mounts.json` | the mount points — the single source the launchers, the Studio card and the folders derive from | hand |
| `team.json` | the Orkeon Studio card | generated from `mounts.json` |
| `run.sh`, `run.cmd` | the launchers | generated from `mounts.json` |
| `settings.example.json` | the crew's Orkeon settings, as an example: it names the environment variable a key is read from, and holds no value | hand |
| the mount-point folders | what the crew reads and writes, each kept by its `.gitkeep` | generated from `mounts.json` |
| `<platform>-app/` | the platform package, when the use case needs one (for Teams: the manifest and its icons) | hand |
| `host/` | the host the use case runs against, when it needs a patched or configured one: the patch, its settings example, its launchers | hand |

`team.json`, `run.sh`, `run.cmd` and the mount-point folders are written by `orkeon-bench scaffold`
from `mounts.json`. The scaffolder runs in an Orkeon workshop, on a team under its `teams/` folder:
copy the use case there, run `orkeon-bench scaffold <slug>`, copy the files back, and commit all of
it together. `examples/README.md` says what is then written by hand. The three files are never
edited by hand otherwise.

### What a use case must carry besides the crew

A use case is not accepted on the strength of its code alone. It carries:

1. **A guide** under `docs/guides/<slug>/`, one flat folder per project, one chapter per step, opening on a chapter that says
   which path to take and closing on the register of the controls.
2. **A control register**, a chapter of the guide with one row per control: identifier, control, expected,
   how it is established, verdict, result. A verdict is `OK`, `gap`, `defect`, `in part`, `not testable`,
   `already there` or `a tool to write`. Its totals are in a table headed `| Verdict | Counted |`, and
   `scripts/build-table.py` recomputes them.
3. **A settings example and no real settings file.** No identifier from a real tenant, no key, no token,
   no account name.

## Adding a project

For an example, steps 1, 2, 5, 6 and 7 are enough, with a README a stranger can follow. Step 5
includes the project count stated above the table.

The steps that build the folder itself — the category, the crew, the sheet, the files derived from
`mounts.json` — are in `examples/README.md` under *Adding a use case*, and are not repeated here.
What surrounds them, at contribution time:

1. **Open an issue first**, with the `use_case_request` form: what the use case is, what it must
   prove, which platform it integrates. A use case that cannot be proven on a real account or tenant
   is published as an example, not as a use case.
2. **Fork the repository and create your branch from `main`** — `feature/<slug>`, `fix/<slug>` or
   `chore/<slug>`, the slug short, lowercase and hyphenated. `main` takes changes only through a pull
   request.
3. **Build the crew and run it.** The guide you write must be the path you actually took, in the
   order you took it, with the refusals you met left in.
4. **Keep your logs, and do not commit them.** A log carries identifiers and sometimes credentials. A
   reviewer may ask you for an anonymised extract in the pull request.
5. **Run the generators**, then the checks (below), and commit the regenerated files with the change
   that made them stale.
6. **Open the pull request**, using the template. Its checklist items each name the check that
   enforces them.

### What a use case must prove

A guide states what was measured, and on what. So:

- **Say which tenant, which licence level and which version.** A reading taken on a personal
  directory is not a reading taken on a professional tenant, and the two behave differently. Where
  the campaign did not establish something, the guide says so rather than generalising.
- **Give every control a verdict.** A control that was never played is marked as not played, not as
  passing.
- **Keep the gaps.** Where the documentation announces one behaviour and the binary does another,
  that is a `gap` — the most useful line in the register, and the one not to delete.
- **Do not state a number you cannot recompute.** Where a count is stated, a script recomputes it, or
  the text says what the number is — an estimate, or a reading taken on a date the text gives.

## Pull requests

1. Fork the repository and create your branch from `main`.
2. If you changed a crew, run it.
3. If you changed what a guide claims, re-run the control it rests on and update the register.
4. If you changed a mount point, regenerate `team.json` and the launchers as `examples/README.md`
   says, and commit them with the folders the change touches.
5. Add the project to the table of the root `README.md`, and its guide — if it brings one — to
   `docs/INDEX.md` and `docs/toc.yml`. `scripts/check-coverage.py` refuses a project, a guide or a
   decision record that none of the three lists.
6. Run the checks below until they are green.
7. Open the pull request, using the template.

## Checks that must pass

```bash
bash scripts/pre-pr-check.sh                 # the local sweep — run this first
python3 scripts/check-english.py             # no French left in a text file
python3 scripts/check-coverage.py            # every project, guide and record is listed
python3 scripts/check-doc-claims.py          # the numbers a rule can recompute; prints the others
python3 scripts/check-links.py               # every relative link and every anchor
bash scripts/check-file-modes.sh             # the executable bit, read from the git index
python3 scripts/build-guide.py --check       # the assembled guide is not stale
bash scripts/generate-examples-index.sh --check
python3 scripts/build-table.py --check       # the totals of the control registers
bash scripts/generate-third-party-notices.sh --check
```

`pre-pr-check.sh` runs the rest in the order the CI does, and its `--self-test` checks the script
itself. A `FAIL` line is fixed before the push. When the CI refuses something the script let
through, add the rule to `.github/pre-pr-checks.md`, its pattern to the script and its case to
`--self-test` **in the same pull request**.

The `--check` modes write nothing: they compare the committed output with what the generator would
produce and exit non-zero when the two differ. A hand edit to a generated file is what turns them
red.

## Writing rules

- **English, everywhere.** File names, headings, prose, comments and quotations. There is no French
  mirror; the reason is `docs/adr/ADR-001`. Only the **identifiers** (a control id, a tool name, an
  agent name) stay as they are; what a platform displayed or a tool answered is translated, in the
  captures as well as in the prose, and no French original is kept beside it. A proper name, a
  control id and a quoted identifier of code are the exceptions. Spelling is British, except in
  code, in product names and in the labels of an interface. Dates are `YYYY-MM-DD`, the decimal
  separator is a point, thousands are grouped by a space. `scripts/check-english.py` catches French
  words in text files; a reviewer checks the images.
- **Cite Orkeon, do not restate it.** Where a chapter would explain what Orkeon already documents,
  link to that documentation. `docs/adr/ADR-002`.
- **No HTML.** Not a page, not a fragment, not a saved export. The site is built, never committed.
- **No key, no token, no real identifier.** Write the *name* of the environment variable. Every
  identifier in a guide is a placeholder.
- **No generated file edited by hand.** The change belongs in the source the script reads:

  | File | Rebuilt by |
  |---|---|
  | `docs/guides/**/guide.md` | `scripts/build-guide.py` |
  | `examples/INDEX.md`, `examples/usecases.json` | `scripts/generate-examples-index.sh` |
  | the inventory of `THIRD-PARTY-NOTICES.md` | `scripts/generate-third-party-notices.sh` |
  | the totals of a control register | `scripts/build-table.py` |

- **The executable bit** on every script meant to be run: `git update-index --chmod=+x <path>`.
- **Comments are English**, and a comment says why the line is there when the line alone does not.

## Commits

Commit messages are in English and follow the history's `type(scope): summary` shape:

```
docs(guide): say which tenant the reading was taken on
fix(examples): correct the /deliverables mount in mounts.json
chore(notices): regenerate after the tooling change
```

`feat`, `fix`, `docs`, `test`, `chore`. One change per commit. A generated file is committed with
the change that made it stale, never on its own.

## Versioning and releases

This repository follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html), and its version
is the version of the **guides it publishes**, not of Orkeon. `CHANGELOG.md` is the single place
that states it — no other prose does, and `git tag` is the authority on what is tagged.

- **Major** — a released guide changes in a way that breaks a reader following it: a step that no
  longer works, a mount that moved, a renamed setting.
- **Minor** — a new use case, a new chapter, a new control.
- **Patch** — a correction that leaves the path intact: a typo, a link, a recomputed count.

A guide under `docs/guides/` that no release has carried yet sits under `[Unreleased]`.

## Questions?

Open a [discussion](https://github.com/Orkeon/orkeon/discussions), or an issue with the form that fits — the templates are in
`.github/ISSUE_TEMPLATE/`. For anything that could be a vulnerability, do not open a public issue:
follow [SECURITY.md](SECURITY.md). Where to ask for each kind of question is
[SUPPORT.md](SUPPORT.md).

## License

By contributing, you agree that your contribution is licensed under the MIT License that covers this
repository — see [LICENSE.md](LICENSE.md). There is no Contributor License Agreement to sign.
