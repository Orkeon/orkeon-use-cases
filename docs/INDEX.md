# Documentation

> **Online** — this tree is built from `docfx.json` by `.github/workflows/docs.yml` and published to
> GitHub Pages on every `v*` tag. The site therefore always documents a tagged version, and no HTML
> is ever committed here: the output of a build goes to `_site/`.

## What this tree holds

This repository publishes projects built with Orkeon: examples that run, and use cases that add a
guide and a verdict on each control that was played. Orkeon itself is a separate product, at
<https://github.com/Orkeon/orkeon> and documented at <https://orkeon.github.io/orkeon/>; this
repository cites it and does not restate it ([ADR-002](./adr/ADR-002-cite-do-not-restate.md)).

This tree has two sections: the guide of the first use case, and the records of the decisions that
shape this repository.

### Microsoft Teams — the first use case

A crew inside Microsoft Teams: a bot that answers in a channel, the tools that let it read and write
in a chat under the user's name, a memory kept person by person, and what a campaign measured on a
trial tenant.

| File | Description |
|------|-------------|
| [The guide](./guides/teams/README.md) | Putting an Orkeon crew inside Microsoft Teams: how it fits together, the figures and what they are worth, which path to take, and the crew it runs on |
| [Start here](./guides/teams/00-start-here.md) | The three paths through the guide, what must be in place before the first step, the captures, and the glossary |
| [A bot in Teams](./guides/teams/01-bot-in-teams.md) | Steps 1-2 and 10-20: the Entra application, the tunnel, the bot that answers in a channel |
| [The `chat_*` tools](./guides/teams/02-agent-tools-chat.md) | Steps 3-9: the tools that let the agents read and write in Teams under the user's name — optional |
| [The crew and the memory](./guides/teams/03-crew-and-memory.md) | Steps 21-27: the crew's files, the per-person memory, and the RAG collection each person gets |
| [What was measured, and what is missing](./guides/teams/04-test-report-and-limits.md) | What the campaign measured, and what this use case cannot do |
| [Possible uses and security issues](./guides/teams/05-possible-uses.md) | What else a crew like this could do, and what it exposes |
| [The demonstration](./guides/teams/06-the-demo.md) | The two demonstrations, test by test, with their figures |
| [The 96 controls, one by one](./guides/teams/07-controls.md) | The register of the controls, with the verdict on each |
| [Orkeon's own documentation](./guides/teams/references.md) | The addresses this guide cites, gathered in one place |

### Architecture Decision Records

Dated, immutable records of the decisions that shape this repository, and the register that states
the current status of each.

| File | Description |
|------|-------------|
| [The register](./adr/README.md) | Number, title, status and date of every record |
| [ADR-001](./adr/ADR-001-english-only.md) | This repository is English only, with no French mirror |
| [ADR-002](./adr/ADR-002-cite-do-not-restate.md) | The guide cites Orkeon; it does not restate it |
| [ADR-003](./adr/ADR-003-two-kinds-of-project.md) | Two kinds of project: the example and the use case |

## Where the rest of the repository lives

The site builds this tree and the repository's root pages. The other trees are read in the repository
itself.

| Tree | What it holds |
|------|---------------|
| `examples/01-teams/01-teams-bot/` | The use case itself: the crew (`crew/`), the patched host (`host/`), the Teams application package (`teams-app/`), the mount points and their folders (`sales/`, `hr/`, `inbox/`, `deliverables/`, `journal/`), `mounts.json`, `team.json`, the launchers, and a settings example |
| `scripts/` | The tooling: the guide assembly (`build-guide.py`), the checks, and the generators of the indexes |

[`README.md`](../README.md) is the repository's front page: what this repository is, and how to
start. How to add a project is in [`CONTRIBUTING.md`](../CONTRIBUTING.md); how to report a
vulnerability, in [`SECURITY.md`](../SECURITY.md).

## Recommended reading paths

The full table is in [Start here](./guides/teams/00-start-here.md#which-path-to-take); these are the
short forms.

### "I want a bot that answers in a Teams channel"

```
00-start-here → 01-bot-in-teams
```

### "I want my agents to read and write in Teams under my name"

```
00-start-here → 01-bot-in-teams → 02-agent-tools-chat
```

02 builds on 01: both use the same Entra application.

### "I want to adapt the crew and its memory"

```
00-start-here → 03-crew-and-memory
```

### "I want to know what was measured, and what is missing"

```
00-start-here → 04-test-report-and-limits → 06-the-demo → 07-controls
```

The limits are stated by the campaign that hit them, and the controls say what was proven, what was
read, and what is still open.
