# What the CI refuses, and how to reproduce it before pushing

This file is the human-readable half of the workflows in `.github/workflows/`. Each one is a gate; a
gate nobody can run locally is a gate that is discovered red after the push. Every row below gives
the exact command that reproduces the job, run from the repository root.

The rule the workflows follow: **one check per workflow**, so the `main` ruleset's required list
stays readable, and every job id is a name a reviewer can read without opening the YAML.

## The checks

| Workflow | Job (the check name) | What it refuses | Reproduce it locally |
|---|---|---|---|
| `ci.yml` | `build-test` | A tracked `*.py` that does not compile; a tracked `*.sh` that `bash -n` refuses; a generated file out of step with what builds it — the guide, the catalogue, the third-party notices, the register's totals; a number in the prose that the tree does not bear out; a project, a guide or a decision record that no index or sheet names; a French word in a text file; a manifest that does not conform | `bash scripts/pre-pr-check.sh` — the whole sweep, this job's steps included; the manifest step alone: `python3 -I scripts/check-manifest.py <guide.md or manifest.json>... <schema.json>`, the schema being the one the manifest names, downloaded first |
| `link-check.yml` | `link-check` | A relative link whose target does not exist; a `#anchor` no heading of the target file produces; a link that escapes the repository | `python3 -I scripts/check-links.py` |
| `file-modes.yml` | `exec-bit` | A tracked `*.sh`, or any tracked text file whose first line is a shebang, committed as anything other than `100755` | `git ls-files -s` — the gate reads the **index**, never the working tree |
| `secret-scan.yml` | `gitleaks` | A credential, token or key anywhere in the **history** of the branch, not only in the diff | `gitleaks git --config .gitleaks.toml --redact --no-banner --verbose .` |
| `dependency-review.yml` | `dependency-review` | A pull request adding a dependency with a high or critical advisory, or one under a licence this project cannot ship | runs on `pull_request` only — there is no base to diff against on a push |
| `docs.yml` | `build` | A broken link, a broken xref or a bad TOC entry in the site `docfx.json` builds | `dotnet tool install -g docfx --version 2.81.0` then `docfx build docfx.json --warningsAsErrors` |

## The required checks

The `main` ruleset requires these to pass before a pull request merges. The ruleset is a repository
setting, not a file — this list is the copy a human reads, and it is the only place the names are
written down together.

```
build-test
link-check
exec-bit
gitleaks
dependency-review
```

`Docs site` / `build` is **not** required: it is path-filtered to the prose, so a pull request that
touches no Markdown and no configuration never runs it, and a required check that a pull request can
skip leaves that pull request waiting on a check that will never report.

The same rule is why `link-check` carries no `paths:` filter, although it reads only Markdown.

## Settings that are not files

These are one-time owner actions, and none can be created from the repository:

- **Settings → Pages → Source: GitHub Actions.** Without it, `docs.yml`'s `deploy` job has no
  `github-pages` environment to deploy to. The site is published on a `v*` tag only.
- **Settings → Environments → `github-pages` → Deployment branches and tags: add the tag rule `v*`.**
  By default the environment accepts the default branch alone, and refuses the tag that publishes.
- **The `main` ruleset**: a pull request, a linear history, the required checks listed above, no
  deletion and no forced push. Nobody bypasses it.
- **The `release tags v*` ruleset**: a `v*` tag is never moved or deleted, since it publishes the site.
- **The dependency graph enabled.** `dependency-review` answers `Forbidden` without it, and a required
  check that cannot pass blocks every pull request.
- **Secret scanning and push protection enabled.** `gitleaks` runs once a push is public; push
  protection refuses a secret it recognises before that.
- **Private vulnerability reporting enabled.** `SECURITY.md` sends reporters to the Security tab,
  and `ISSUE_TEMPLATE/config.yml` links to the same place; with the feature off, both lead nowhere.

## What is deliberately not checked

Naming these matters as much as naming the checks: a reader who assumes a gate exists stops looking.

| Not checked | Why |
|---|---|
| The text inside an image, and the quality of a translation | `scripts/check-english.py` reads text files and looks for French words. A reviewer opens the images and reads the prose. |
| The numbers of a guide that has no rule | `scripts/check-doc-claims.py` names the guide instead of passing it in silence. |
| Whether an `example` runs | Nothing runs the projects in CI: they need a model, and often an account. |
| TypeScript | `examples/01-teams/01-teams-bot/` carries a `tsconfig.json` but no `package.json` and no lockfile — the crew is compiled by the Orkeon CLI, with its own toolchain. Pinning a `tsc` here would declare a toolchain this repository does not have. |
| `*.cmd` syntax | `run.cmd` is read by `cmd.exe`, which the Linux runner does not have. |
| External URLs | The link check never reaches the network: a check that depends on someone else's site goes red when that site is down. `docs/guides/teams/references.md` gathers the addresses this repository cites. |
