> **See also**: [the register](./README.md) · [ADR-001](./ADR-001-english-only.md) · [ADR-002](./ADR-002-cite-do-not-restate.md)

# ADR-003 — Two kinds of project: the example and the use case

**Status**: Accepted · **Date**: 2026-12-29
· **Scope**: `examples/**`, the sheets, the guides they name, and the scripts that read them

## Context

This repository will hold many projects. The first one is demanding: a crew, an eight-chapter guide and
96 controls played or read on a real platform. Asking the same of a twenty-line example would keep small
examples out; asking nothing would let any project claim results nobody can judge.

## Decision

1. **A project declares its kind** in `usecase.yaml`: `kind: "example"` or `kind: "use-case"`.
2. **An `example`** shows how something is done. It needs a sheet, a README and code that runs. It claims
   no measured result.
3. **A `use-case`** proves that something works on a real platform. It also needs a crew and a guide, and
   that guide holds a **control register**: one row per control, with a verdict and a result.
4. **A guide belongs to one project**, at `docs/guides/<slug>/`, and the sheet names it.
5. **Logs, trials and raw captures are not published.** They carry identifiers, sometimes credentials, and
   few readers open them. The register says what was done, what was expected and what was found.

## Consequences

- **A small project can be added** without a guide.
- **A verdict is its author's report.** A reader cannot check it from this repository: they repeat the
  control. The guide and the root README say so.
- **The scripts enforce the difference.** `generate-examples-index.sh` refuses a use case without a crew or
  a guide; `check-coverage.py` refuses a guide without a verdict table, one that two projects name, and one
  that no sheet names.
- **`check-doc-claims.py` has rules for the Teams guide only.** It names any other guide on each run.

## Alternatives rejected

- **One demanding kind.** It would keep small examples out.
- **Publishing the evidence beside the guide.** It made up most of the files of the repository, had to be
  translated and anonymised by hand, and was the likeliest place for a real identifier to remain.
- **Folding the guide into the project's folder.** The site is built from `docs/`, and the folder would no
  longer be a thing one can copy and run.
