> **See also**: [the register](./README.md) · [ADR-001](./ADR-001-english-only.md)

# ADR-002 — The guide cites Orkeon; it does not restate it

**Status**: Accepted · **Date**: 2026-12-21
· **Scope**: `docs/guides/teams/**` — the guide's chapters, and the page that gathers the addresses they cite

## Context

Orkeon is a product with its own repository and its own documentation. This repository publishes use
cases of it: here, a bot in Teams, a crew, its memory, the tools that read and write in a chat, and
what a campaign measured on a real tenant.

A guide has to explain enough for a reader to follow it, and the temptation is to explain the product
itself — what a crew is, how one is written, how one is run, what memory is, how orchestration works.
The product's documentation already does that, at <https://orkeon.github.io/orkeon/>, and it is
deployed from the product's own repository: it moves when the product moves. This repository does not
own it and cannot keep a copy of it true.

The name `orkeon.org` was once given as the home of the documentation. It is **not a documentation
site**: in the product's repository it appears as an e-mail domain — including the enforcement address
of this repository's own `CODE_OF_CONDUCT.md` — and as the base of a JSON Schema `$id`
(`https://orkeon.org/schemas/llmproviders-test/providers.schema.json`). Neither role is a site, and
the documentation is published at the address above.

## Decision

1. **Nothing is deleted and nothing is replaced.** Every chapter of the guide is kept.
2. **Where a chapter would explain something Orkeon already documents, it cites that documentation by
   link instead of re-explaining it.**
3. **Three addresses, and no other**: the product, `https://github.com/Orkeon/orkeon`; its
   documentation, `https://orkeon.github.io/orkeon/`; the workshop this campaign's crew and guide come
   from, `https://github.com/Orkeon/orkeon-workshop`.
4. **The addresses are gathered on one page of the guide** (`docs/guides/teams/references.md`) rather
   than repeated in every chapter, so that a moved address is corrected once.
5. **`orkeon.org` is never cited as documentation.** The one occurrence of the name in the guide is a
   recorded demo prompt — *look at orkeon.org and tell me what they offer*. That is an input of a trial, kept because it is what
   was asked, and it is not a citation.
6. **The guide keeps what only it can say**: the tenant's configuration, the steps on screen, the
   tools this campaign used, the figures it measured, and what it could not establish. That last part
   is the guide's own contribution and has no counterpart in any manual — a limit stated by the people
   who hit it is worth more than a description of the product at its best.

## Consequences

- **The guide is not self-contained.** A reader who follows a citation leaves this repository, and a
  link that rots is a defect this repository cannot repair by itself: CI checks relative links and
  anchors, not whether a page of another site still exists.
- **The guide depends on a site it does not control.** A page renamed in the product's documentation
  breaks a citation here, and the repair is a new address — not a new chapter, and not a copy.
- **The boundary has to be judged chapter by chapter.** "What Orkeon already documents" is not a list.
  Too much citation makes the guide unusable on its own; too little makes it a second manual. The test
  applied is whether the sentence is about the product in general, which is cited, or about this use
  case in particular, which is kept.
- **A citation is not a copy.** A reader on a machine with no network cannot open the cited page. The
  guide's own steps are therefore written to be followed without it, and a citation is never the only
  place a step is explained.
- **The addresses are a small, maintained set.** Gathering them on one page costs a page that carries
  no prose of its own, and buys a single place to correct.

## Alternatives rejected

- **Restating what Orkeon documents, so that the guide stands alone.** It would make this repository a
  second, always-stale copy of a manual it does not own: every product release would leave the copy
  behind, and a reader would hold two texts with no way to tell which one is true. Rejected.
- **Dropping the chapters that explain Orkeon.** The guide's continuity would go with them: a reader
  arrives at the concept where the guide uses it, and sending them away at that point loses them.
  Rejected.
- **A vendored copy of the documentation.** The same staleness with a build to maintain, a licence
  question this repository does not need, and a translation problem of its own (ADR-001). Rejected.
