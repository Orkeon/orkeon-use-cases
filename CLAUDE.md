# CLAUDE.md

This repository publishes use cases of Orkeon, which is a separate product. Start from
`docs/INDEX.md`. `CONTRIBUTING.md` holds the folder contract, the two kinds of project, the
writing rules and the commit format; `docs/adr/` holds the reasons. This file adds what they do not say.

## Checks

```bash
bash scripts/pre-pr-check.sh               # every check a machine can run offline, in seconds
bash scripts/pre-pr-check.sh --self-test   # after a change to the sweep or to a script it runs
python3 -I scripts/check-manifest.py <guide.md or manifest.json>... <schema.json>   # after a change to a Teams manifest
```

- The Stop hook, `.claude/hooks/on-stop.sh`, runs the sweep whenever a session changed the tree, and
  sends the failures back up to three times. A `FAIL` is fixed at its cause; a check is never weakened,
  because it is the only thing between a mistake and a public page.
- The syntax and executable-bit checks read the **git index**, so a new script is checked only once it is
  staged: `git update-index --add --chmod=+x <path>`, since NTFS keeps no executable bit. The other
  checks read the working tree.
- A `note` line is not a pass: it names a check this machine did not run, or content no rule reads.
  `.github/pre-pr-checks.md` says how to run the first kind.
- `check-manifest.py` makes no network call: download the schema the manifest names first.
- `check-doc-claims.py` has rules for the Teams guide only. The counts of another guide are verified by
  hand, or a rule is added with the guide.

## Working here

- **Branch first.** `main` takes changes through a pull request only: `feature/`, `fix/` or `chore/`,
  then a short hyphenated slug.
- **Generated files are never edited by hand**: the next run loses the edit and `--check` turns the CI
  red. Change the source, run the generator listed in `CONTRIBUTING.md`, commit both together.
- **A script counts, it does not decide.** The totals of a control register are computed; a verdict is a
  human reading. Do not change a verdict without a control that was run again.
- **English everywhere**, the text inside images included (`docs/adr/ADR-001`, which lists the
  exceptions). No script reads images: open the ones you add.
- **Link to Orkeon's documentation instead of explaining it** (`docs/adr/ADR-002`): a copy goes stale
  without anyone noticing. The addresses for the Teams guide are in `docs/guides/teams/references.md`.
- **No key, token or real identifier**, tenant, bot, channel and account ids included: the repository is
  public and its history is permanent. A settings file names the environment variable that holds a key,
  and only `*.example.json` files ship. Logs stay out for the same reason.
- **A false positive of the secret scan** is allowed by its value in `.gitleaks.toml`, never by its path:
  a path would hide a real credential added to that file later.
- **After a push to an open pull request**, read `gh pr checks <n>` until every check has ended. When the
  CI refuses what the sweep accepted, add the rule to `.github/pre-pr-checks.md`, the sweep and its
  self-test in the same pull request.

## What the tree does not show

- **Orkeon is installed here, not built**, with one exception: the Teams guide patches `orkeon-host`,
  because no published release carries that fix yet. `host/rebuild.sh` compiles it into `bin-patched/`,
  which is never committed.
- **The version of this repository lives in `CHANGELOG.md` alone.** A guide that names a version of
  Orkeon names a dependency, and is corrected when the guide is run again.
- **The French originals, the logs and the untouched captures are kept outside this repository.** Do not
  look for them, and do not cite them.
