# Security Policy

## Supported versions

| Version | Supported |
|---|---|
| The latest released guide | ✅ |
| Older releases | ❌ |

Only the latest released guide receives corrections. Before the first release, `main` is what is
supported.

## Reporting a vulnerability

**Please do not open a public issue for a security vulnerability.**

Report it through GitHub Private Vulnerability Reporting on this repository — the **Security** tab,
then **Report a vulnerability**. What to include:

- what the vulnerability is, and what it lets someone do;
- the steps to reproduce it, or a proof of concept;
- the file it is in — a crew, a guide's step or a script.

We aim to acknowledge reports within **72 hours** and to provide a remediation plan or a fix within
**30 days** for confirmed issues.

## Scope

**In scope.** Everything this repository publishes:

- the crews under `examples/`, and the host configuration and patch that go with them;
- the guides under `docs/guides/`, where a step as written would leave a reader exposed — a
  permission asked for that is wider than the step needs, an allow-list left open, a secret that the
  text tells the reader to put in a file;
- the tooling under `scripts/`, and the workflows under `.github/`;
- the captures and the sample data, where they carry something they should not: a credential, a real tenant
  identifier, an account name, a personal datum.

**Out of scope here.** Vulnerabilities in **Orkeon itself** — the runtime, its tools, its host —
belong to the [Orkeon repository](https://github.com/Orkeon/orkeon), which carries its own security
policy and a threat model of the runtime. Report them there, not here. This repository documents
crews built on Orkeon; it does not ship Orkeon.

## Threat model

A use case in this repository is a crew that **executes tools the model chooses**, on a machine that
holds **real accounts**, against a **platform other people also use**. Four things follow, and each
one is a place a report is likely to land.

**1. The crew acts with real rights, in a real platform.** The Teams use case declares `file_read`,
`file_write`, `directory_read`, `csv_reader`, `docx_reader`, `xlsx_reader`, `pdf_reader`, `grep`,
`relational_database_query`, `rag_search`, `web_scrape`, `http_api` and `chat_attach`, plus a
calendar server over MCP and two tools of its own. `chat_attach` posts into Microsoft Teams **as the
signed-in user**, and `http_api` and `web_scrape` reach the network. A crew that both reads what
strangers wrote and can send outward is the combination to watch: the guide's crew is configured so
that what it reads is marked untrusted and screened, and the platform's own allow-lists — the places
it may read, the places it may post — are closed when empty. A crew contributed here that opens an
outbound channel on the strength of untrusted input is a security report, not a style remark.

**2. A crew that reads untrusted input declares no shell.** The example crew declares no
`shell_command` and no `code_interpreter`, deliberately: `shell_command` is registered by default in
Orkeon's runners, and in a container it is unconfined. A contribution that adds one to a crew that
reads mail, chat, a web page or a file written by someone else will be refused.

**3. The host's Teams channel is reachable from the internet.** The guide's setup puts a public HTTPS
tunnel in front of `orkeon-host`, because that is what Microsoft Teams calls. The host validates a
Bot Framework token before it reads a request body, and its `AllowedUserIds` list refuses to start
the channel when it is empty. Anyone following the guide is asked for the narrowest tunnel route and
the shortest allow-list that works; a guide step that widens either without saying why is in scope.

**4. The scan reads the full history.** The secret scan is configured over the full history, not the
diff, and its allowlist entries name a **value**, never a path. A match that is a real credential is
rotated and purged, not listed. No raw log is published here: a log can carry identifiers, credentials,
and hostile text that a run read.

## No key ever reaches a file

This is a rule of the repository, not a recommendation, and it holds for contributions too:

- A settings file is an **`*.example.json`**. It names the **environment variable** a key is read from —
  `ApiKeyEnvVar`, `SecretEnvironmentVariable` — and holds **no value at all**.
- Real settings files, `.env` files, `*.key`, `*.pem` and `*.pfx` are in `.gitignore` and never
  committed.
- No identifier from a real tenant — tenant id, bot id, channel id, account, directory name —
  reaches a file here. Every identifier in a guide is a placeholder.
- A secret found in a pull request is rotated first, and purged from the history second.

## Hardening when you run a use case

- **Grant the narrowest rights that work.** A Teams account's read and send allow-lists are operator
  configuration, and an empty list allows nowhere. Start from empty and add the one place you need.
- **Prefer a draft to a send.** Where a crew can prepare an action instead of performing it, the
  guide says so; keep it that way until you have watched the crew behave.
- **Give the crew its own settings file.** Accounts declared in a shared settings file are visible to
  every crew that resolves it.
- **Bound the run.** Tool calls, depth, wall time and tokens are limits the runtime enforces; leave
  them on.
- **Treat everything a tool reads as untrusted.** Marking and screening reduce the risk; they do not
  remove it.

## Verifying what you have

This repository publishes Markdown, images and scripts — there is no binary to install from here,
and nothing it ships runs by itself. What can be verified is what a guide claims:

- A guide's register gives each control a verdict, and says whether it was played or only read. The logs
  behind it are not published: repeat the control to check it.
- The counts a rule can settle are recomputed by `scripts/check-doc-claims.py`, and a README that
  disagrees fails the build. The script prints the numbers it cannot settle.

Orkeon's own installation and its verification procedure are documented upstream, in the
[Orkeon repository](https://github.com/Orkeon/orkeon) and at <https://orkeon.github.io/orkeon/>.
