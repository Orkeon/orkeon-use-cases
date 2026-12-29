# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

This repository is versioned by the **guides it publishes**, not by the version of Orkeon a guide
was written for. One entry per released guide; a guide that no release has carried yet sits under
`[Unreleased]`, and the release that carries it moves the entry out unchanged, under its version and
its date. What a major, a minor and a patch mean here is stated in
[CONTRIBUTING.md](CONTRIBUTING.md#versioning-and-releases).

## [Unreleased]

### Added — the first use case: a crew inside Microsoft Teams (2026-12-21)

**The crew.** `examples/01-teams/01-teams-bot/` — a crew behind a
Teams-managed bot: an employee writes their request in the channel where they already talk to the
bot, and the answer comes back in the same thread. The figures in an answer are computed by a
deterministic tool and never estimated; the crew asks before it writes anywhere; a file can be
dropped off and one handed back. The folder carries its five mount points (`mounts.json`), its
Studio card, its launchers, an example settings file, the sample dataset it runs on, the Teams
application package, and the host patch it needs.

**Its guide.** `docs/guides/teams/` — eight chapters, from the Teams developer portal to the crew's
memory, with a chapter that states what was measured and what the campaign left open, and a chapter
that gives the register of the controls one by one. Its `README.md` says what the guide covers and
what it cites.

**The tooling.** `scripts/` — the generators that build the catalogue, the
assembled guide and the third-party inventory, and the checks that recompute what the prose claims.

**The governance.** `README.md`, `CLAUDE.md`, `CONTRIBUTING.md`, `SECURITY.md`, `SUPPORT.md`,
`CHANGELOG.md`, `NOTICE.md`, `THIRD-PARTY-NOTICES.md`, with `LICENSE.md` and `CODE_OF_CONDUCT.md`.

### Changed — before the first publication (2026-12-29)

- **Two kinds of project**, `example` and `use-case`, declared in the sheet
  ([ADR-003](docs/adr/ADR-003-two-kinds-of-project.md)). The generators accept projects with a
  dependency manifest, their own images or no crew.
- **The shipped crew answers in English.** It no longer files documents into the read-only `/sales`
  and `/hr`, and no longer denies having a calendar.
- **The host settings example starts.** It mounted `/inbox`, which the host refuses when files are
  enabled, and left out `/sales` and `/hr`.
- **The figures tool reads `12,400` as twelve thousand four hundred**, and the calendar server
  refuses a day it does not understand instead of booking today.
- **Remaining fragments of real identifiers were removed**, and more captures were retouched.
- **The campaign's logs, trials and screenshots are not published.** The guide keeps the register of the
  controls, with a verdict and a result for each.
- `scripts/check-english.py` looks for French words left in text files.

### Notes on this release

- **The guide needs a patched host.** It builds `orkeon-host` from
  `examples/01-teams/01-teams-bot/host/PATCH-campaign-teams-01.patch`, because no published Orkeon
  release carries that fix yet. The guide says so where it applies it, and the patch ships in the
  repository.
- **No Azure subscription and no credit card are needed.** The bot is created in the Teams developer
  portal, and the public HTTPS endpoint is a free, account-less tunnel. The guide says this first,
  because Orkeon's own documentation describes an Azure Bot resource that the path here does not
  need.
- **English only.** This repository publishes no French mirror and no French file of any kind; the
  decision and its reason are `docs/adr/ADR-001`. What an interface displayed, a tool answered or a
  message said is translated, the labels inside the captures included, and no French original is kept
  beside it.
- **What the first round does not cover**, and the guide does not claim: files in Teams through the
  host's own file routes (they need a certificate and a Teams permission the campaign did not have —
  `chat_attach`, for its part, was proven without one), the national clouds, which are not supported,
  and the China cloud, which is refused.
