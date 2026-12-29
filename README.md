# Orkeon use cases

**Projects built with [Orkeon](https://github.com/Orkeon/orkeon), a runtime for teams of AI agents:
examples you can run, and use cases proven on real platforms.**

Orkeon runs a *crew*: agents, tasks and tools whose files, endpoints and budget are declared, then
enforced. This repository shows what crews are good for. It grows over time, and holds two kinds of
project:

| Kind | What you get |
|---|---|
| **Example** | code that runs, and a README that says how |
| **Use case** | a crew, a step-by-step guide from an empty machine to a working result, and the list of what was tested on the real platform, with a verdict on each control |

## The projects

**1** project so far.

| Project | Kind | Platform | Folder | Guide |
|---|---|---|---|---|
| **Front desk assistant** — employees ask a question in Teams and get an answer whose figures are computed by a tool, never by the model | use case | Microsoft Teams | [`examples/01-teams/01-teams-bot/`](https://github.com/Orkeon/orkeon-use-cases/tree/main/examples/01-teams/01-teams-bot) | [Putting an Orkeon crew inside Microsoft Teams](docs/guides/teams/README.md) |

The [generated catalogue](https://github.com/Orkeon/orkeon-use-cases/blob/main/examples/INDEX.md) gives the details of each project.

## Quick start

You need Bash (WSL on Windows), Python 3 and the
[`orkeon` command line](https://orkeon.github.io/orkeon/).

```bash
git clone https://github.com/Orkeon/orkeon-use-cases.git
```

Then open the README of the project you chose: it lists what to prepare before the first run. The
front desk assistant needs four setup steps (a memory database, a settings file, a calendar server
and a model), and its bot in Teams needs a host built once from a patch. Its guide starts with
[which path to take](docs/guides/teams/00-start-here.md).

## What a use case guarantees, and what it does not

- **Its steps were performed on the platform it names**, on a real account or tenant. Each control
  has a verdict, and a gap between the documentation and the behaviour is written down.
- **Its logs are not published.** The verdicts are the author's own report. The guide says what was done
  and what was expected, so that you can repeat a control.
- **It proves one setup, not all of them.** The guide says which version, which licence and which
  tenant. Yours may behave differently.
- **Some numbers are recomputed by a script, others are not.** The checker prints those it cannot
  settle: durations, costs and readings taken on a given date.

The front desk assistant has one more limit: the campaign ran the French original. The English crew
published here was translated and corrected afterwards, and **has not been re-run against Teams**.

An example makes none of these claims.

## Repository layout

| Folder | What it holds |
|---|---|
| [`examples/`](https://github.com/Orkeon/orkeon-use-cases/tree/main/examples) | the projects, one folder each, grouped by category |
| [`docs/`](docs/INDEX.md) | the guides, and the decisions that shape this repository |
| [`scripts/`](https://github.com/Orkeon/orkeon-use-cases/tree/main/scripts) | the generators and the checks |

## Contributing

Examples, use cases and corrections are welcome: [CONTRIBUTING.md](CONTRIBUTING.md) says what each
kind of project must carry. Questions go where [SUPPORT.md](SUPPORT.md) says, and vulnerabilities
through the private route of [SECURITY.md](SECURITY.md). Everyone follows the
[Code of Conduct](CODE_OF_CONDUCT.md).

This repository does not document Orkeon itself: see the
[product repository](https://github.com/Orkeon/orkeon) and
[its documentation](https://orkeon.github.io/orkeon/).

## Licence

MIT — see [LICENSE.md](LICENSE.md). What comes from elsewhere is listed in
[THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
