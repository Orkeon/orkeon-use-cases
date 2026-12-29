# Third-party notices

This file says what this repository redistributes, whose work it is, and under which licence. It
exists because a repository that copies material from somewhere else carries the obligation to say
so — not because it ships a large dependency closure. It does not.

**What is in here, and what is not.** The sections below the inventory are hand-written. The
inventory itself is recomputed from the tree by `scripts/generate-third-party-notices.sh`, whose
`--check` mode exits non-zero when the committed file and the tree disagree.

## What this repository redistributes

### This repository's own work

Everything else in the tree: the crews under `examples/`, the guides under `docs/guides/`, the
tooling under `scripts/`, and the root governance files.
Copyright (c) 2026 Orkeon Contributors, MIT — see [LICENSE.md](LICENSE.md).

### Material that is not this repository's own work

**1. `examples/01-teams/01-teams-bot/typings/orkeon.d.ts` — the Orkeon Scripting DSL TypeScript
declarations.** This is the one file of redistributed **code** in this repository. Its own first
lines say where it comes from and that it must not be edited:

```
// Orkeon Scripting DSL - TypeScript declarations (Orkeon 1.5.0)
// Rolled up by orkeon-update from Orkeon/orkeon@5efd1e68016f7130e3be0cc4dc0fb05da6f91be2, src/scripting/Orkeon.Scripting/Typings/*.d.ts
// DO NOT EDIT - rebuilt on every orkeon-update
```

It is generated from the Orkeon project's own source, it is redistributed here so that a reader can
edit the crew with type information, and it carries the Orkeon project's copyright and licence:
MIT, Copyright (c) 2024-2026 Orkeon Contributors. It is not covered by this repository's own
copyright line, and editing it here changes nothing — `orkeon-update` rebuilds it.

**2. The captures — 15 `.webp` images.** They are in `docs/guides/teams/images/`, the figures the guide
cites. They are **this repository's own captures of
third-party interfaces** — the Microsoft Teams client, the Microsoft Teams developer portal, the
Microsoft 365 admin centre and Microsoft Entra — reproduced to show the reader what each step looks like. They are **retouched**: real identifiers were
replaced by placeholders, French labels and messages by English ones, and the initials of real
accounts were painted over. The interfaces
depicted, and the names and logos they carry, belong to their owners; nothing here is endorsed by
them, and the captures are not licensed from them. This repository's MIT licence covers its own
contribution to these images only: it grants no right over the interfaces, names, logos or artwork
they show.

**3. The application icons — 2 `.png` images.** `examples/01-teams/01-teams-bot/teams-app/color.png`
and `outline.png`: the colour and outline icons of this repository's own Teams application package.
They were produced for that package and carry no third-party artwork.

**4. The host patch — `examples/01-teams/01-teams-bot/host/PATCH-campaign-teams-01.patch`.** A
unified diff against the Orkeon project's source, applied by the guide because no published Orkeon
release carries the fix it makes. A diff is not the code it patches, but its context lines quote
that code: those lines are Orkeon's, MIT, Copyright (c) 2024-2026 Orkeon Contributors, and the patch
is redistributed under the same licence as the file it patches.

**5. `CODE_OF_CONDUCT.md`.** Adapted from the
[Contributor Covenant](https://www.contributor-covenant.org), version 2.1, licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The changes are the enforcement contact
and the layout.

### What this repository does not redistribute

- **No third-party library.** No vendored source tree and no compiled artefact is committed. A
  project may carry a dependency manifest: it names what the reader installs, and the inventory
  below lists it. The generator refuses a compiled library.

- **No Microsoft code, SDK or binary.** The Teams bot of the first use case is created in Microsoft's
  own developer portal, and the crew reaches Microsoft's APIs over the network at run time. Nothing
  from Microsoft is copied into this repository.
- **No dataset.** The sample data under `examples/01-teams/01-teams-bot/sales/` and `hr/` is
  invented for the example; it describes no real person, company or transaction.
- **No container image, no installer, no binary release.** This repository publishes Markdown,
  images, data and scripts.

## What this repository cites, and does not redistribute

Named here because the guides lean on it, not because any of it is copied in. Each one is installed
or reached by the reader, from its own source, under its own licence.

| Software | How the guides use it | Licence, as its own project states it |
|---|---|---|
| [Orkeon](https://github.com/Orkeon/orkeon) | the runtime that executes the crews; the whole subject of this repository | MIT — Copyright (c) 2024-2026 Orkeon Contributors |
| Microsoft Teams, the Teams developer portal, Microsoft Graph, Microsoft Entra ID, the Microsoft 365 admin centre, Bot Framework | the platform the first use case integrates; the bot is created there and calls it at run time | Microsoft's own terms; no Microsoft code is redistributed here |
| The Teams application manifest schema | `scripts/check-manifest.py` validates a manifest example against Microsoft's published schema, which the reader downloads — the schema is read as data and is not redistributed here | Microsoft's own terms |
| Cloudflare Tunnel (`cloudflared`) | the public HTTPS endpoint Microsoft Teams calls, in the guide's setup — a free, account-less tunnel | Cloudflare's own terms |
| Jint | the JavaScript runtime the crew's `.ork.ts` tools execute on, named in the crew's own comments — it is part of Orkeon, and is not redistributed here | its own project's licence, via Orkeon |
| Python 3 | runs `scripts/*.py` and the calendar MCP server of the example; both import the standard library only | PSF licence; the interpreter is the reader's |

Orkeon's own third-party notices — the complete inventory of what the product redistributes, which
is a much longer list than this one — are in the
[Orkeon repository](https://github.com/Orkeon/orkeon/blob/main/THIRD-PARTY-NOTICES.md). This file
does not restate them.

## The inventory

<!-- GENERATED PART — DO NOT EDIT BY HAND. -->
<!-- Regenerate with: bash scripts/generate-third-party-notices.sh -->

Established by reading the tree.

| # | Path | Kind | Count | Origin | Licence |
|---|---|---|---|---|---|
| 1 | `examples/01-teams/01-teams-bot/typings/orkeon.d.ts` | TypeScript declarations, generated | 1 file, 5009 lines | rolled up from `Orkeon/orkeon@5efd1e6`, `src/scripting/Orkeon.Scripting/Typings/*.d.ts` | MIT, © 2024-2026 Orkeon Contributors |
| 2 | `docs/guides/teams/images/*.webp` | figures of the guide | 15 | this repository's own captures, retouched: identifiers replaced, labels in English | MIT for this repository's own contribution; the interfaces belong to their owners |
| 3 | `examples/01-teams/01-teams-bot/teams-app/color.png` · `outline.png` | application icons | 2 | produced for this repository's application packages | MIT |
| 4 | `examples/01-teams/01-teams-bot/host/PATCH-campaign-teams-01.patch` | unified diff | 1 file | its context lines quote Orkeon's source | MIT, © 2024-2026 Orkeon Contributors |
| 5 | `CODE_OF_CONDUCT.md` | adapted text | 1 file | Contributor Covenant 2.1, <https://www.contributor-covenant.org> | CC BY 4.0 |

Everything else in this repository is this repository's own work under the MIT licence of
[LICENSE.md](LICENSE.md).

## How this file is kept true

- The inventory's counts are recomputed from the tree by
  `scripts/generate-third-party-notices.sh`; `--check` writes nothing and exits non-zero when the
  committed file and the tree disagree.
- A change that adds redistributed material adds it here, in the same commit. A change that removes
  it removes the row.
- `scripts/check-doc-claims.py` recomputes the numbers of the prose it has a rule for, and lists the
  others as unchecked.

## Reporting a problem with this file

If something here is copied from your work and is not credited, or is credited wrongly, open an
issue. A correction is made in the file and in the commit that follows — this is a notice, and a
notice that is wrong is worse than none.
