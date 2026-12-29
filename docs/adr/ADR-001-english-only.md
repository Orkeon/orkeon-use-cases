> **See also**: [the register](./README.md) · [ADR-002](./ADR-002-cite-do-not-restate.md)

# ADR-001 — This repository is English only, with no French mirror

**Status**: Accepted · **Date**: 2026-12-29
· **Scope**: every file of this repository — folder names, file names, prose, images and generated files

## Context

This repository is modelled on `github.com/Orkeon/orkeon`, which is bilingual by contract: its root
files and its documentation carry a French twin, and its CI fails when a twin is missing.

The first use case published here was developed and measured **in French**: its crew answered
French-speaking colleagues, and its folders, agents, prompts, logs and captures were French. The
reader this repository is written for is an English-speaking developer.

## Decision

1. **No French mirror.** No `*.fr.md`, no `docs/fr/`, no parity check. This is a deliberate departure
   from the model.
2. **Everything is in English, names included.** Paths, file names, mount roots, crews, agents, tasks,
   teams, channels and test values are translated: they are names this repository chose.
3. **No French original is kept beside its translation.** What an interface displayed, a tool answered
   or a message said is published in English. The originals stay outside this repository.
4. **The text inside an image is translated in the image.** A published capture is therefore
   retouched, and is not the pixels that were recorded. Identifiers and account initials are masked in
   the same way. In four figures of the Teams guide (`03`, `04`, `15` and `18`) the change goes further
   than a translation: the agent's label was redrawn as "Keeper of the per-person history", the role
   the delivered crew gives it.
5. **What is not translated:**
   - a **proper name** — a person, an invented company, a town, the private Teams channel `pilotage`;
   - a **code that keys a register** — `PLAN-M-02`, `FICHE-A-01`, `HORS-01` — because the guide's
     chapters are joined on it;
   - an **identifier of code** — a tool (`chat_send`), a setting key, a source file and its line.
6. **Figures keep one format.** Thousands are grouped by a **space** (`12 400`, as ISO 80000-1
   recommends): a comma would read as a decimal to some readers and split a CSV row. The decimal
   separator is a point, a date is `YYYY-MM-DD`, `€` stays, and an amount before tax reads
   `excl. tax`. Translating a label never changes a value.
7. **A mirror can be added later.** The English files carry the unsuffixed name, so twins could be
   added without renaming anything.

## Consequences

- **A French-speaking reader reads English**, in the guide and in the captures.
- **The measurements come from the French crew.** The shipped crew is its translation with a few
  corrected instructions: it always answers in English, does not file documents into the read-only
  `/sales` and `/hr`, and no longer denies having a calendar. It loads, and its 18 tools resolve; it
  has not been run against a tenant. The guide says so in `00-start-here.md`, under **Language**.
- **A published capture is a translated copy**, not an untouched original. A reader who needs the
  original cannot find it here.
- **Only part of the rule is checked.** `scripts/check-english.py` finds French words in text files.
  It reads neither images nor style: a review does.

## Alternatives rejected

- **English with French twins, as the model does.** Every change would be made twice, for a reader who
  needs only one of them; without a CI check, the two would drift.
- **Keeping French wherever a string has to be matched.** An English reader could not read the line.
- **Publishing the French originals as dated records.** They are preserved outside this repository;
  publishing them would bring back the second language this decision removes.
