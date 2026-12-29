# Architecture Decision Records

Dated, immutable records of the structural decisions this repository took. A superseded ADR keeps its
original text as an archive; the superseding one links back.

The tree is copied from the model repository, `github.com/Orkeon/orkeon`. Its numbering starts at
002, a gap kept rather than closed so that existing cross-references stay stable; this repository has
no such gap, so its numbering starts at 001.

## What an ADR is here

A record of a decision that shapes this repository, and that a reader would otherwise have to guess:
why a tree has the shape it has, why a file the model carries is absent here, why a convention is
followed against the obvious alternative. It is not a changelog, not a design document and not a
tutorial — a chapter of the guide explains how something is done, an ADR explains why it is done this
way and not the other way.

## When one is written

Write one when the decision is structural — it holds for the whole repository, or for a whole tree of
it — and when at least one of these is true:

- **It departs from the model.** The shape of this repository is the model's; a departure from it is
  the first thing a reader will question, and it is invisible in the files themselves.
- **It is not cheap to reverse.** A language, a naming convention, a tree that other files cite.
- **It removes something.** A file or a gate the model has and this repository does not.
- **It is a refusal.** The alternative is defensible and a reader will ask why it was not taken.

Do not write one for a decision a file already states in its own text, and do not write one for a
choice that has only one possible answer.

## The shape

Every ADR carries `**Status**` and `**Date**` in `YYYY-MM-DD`, then `## Context`, `## Decision` and
`## Consequences`; `## Alternatives rejected` follows when alternatives were weighed. **A decision
with no cost is not written honestly**: `## Consequences` names what the decision costs, not only what
it buys.

Once accepted, the text of an ADR is not rewritten. A later decision that reverses it is a new ADR,
and the older one's status becomes `Superseded by ADR-NNN`.

## The register

| ADR | Title | Status | Date |
|---|---|---|---|
| [ADR-001](./ADR-001-english-only.md) | This repository is English only, with no French mirror | Accepted | 2026-12-29 |
| [ADR-002](./ADR-002-cite-do-not-restate.md) | The guide cites Orkeon; it does not restate it | Accepted | 2026-12-21 |
| [ADR-003](./ADR-003-two-kinds-of-project.md) | Two kinds of project: the example and the use case | Accepted | 2026-12-29 |
