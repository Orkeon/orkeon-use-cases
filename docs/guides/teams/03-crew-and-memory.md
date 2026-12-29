# The crew and the memory

For a reader who wants to understand, adapt or replace the crew that answers. You finish with a
per-person memory that survives between conversations, and a crew whose figures come from a
deterministic tool rather than from the model. It assumes the bot answers:
[01](01-bot-in-teams.md). [02](02-agent-tools-chat.md) is not needed.


## The files of the use case's folder

| File | What it is |
|---|---|
| `README.md` | the crew's own sheet: what it does, how to run it, what it does not do |
| `run.sh` · `run.cmd` | the launchers: they run `orkeon run crew/crew.ork.ts` from this folder, with the mounts of `mounts.json` |
| `team.json` | the card Orkeon Studio reads |
| `mounts.json` | the mount points, the single source the launchers and the card are built from |
| `settings.example.json` | the settings template — copy it to `<your workshop>/settings/<slug>/appsettings.json` |
| `crew/crew.ork.ts` | the crew: three agents, three tasks |
| `crew/crew.files.yaml` | the crew's folders a person may reach from the conversation, under the host |
| `crew/tools/index.ts` | the crew's tools gathered, and `pickTools`, which hands each agent its named subset |
| `crew/tools/aggregate/` | the deterministic figure tool |
| `crew/tools/memory/` | the memory tool |
| `tsconfig.json` · `typings/` | the TypeScript configuration of the crew, and the type declarations Orkeon's DSL needs |
| `prepare-memory-store.sh` | creates the memory table before the first run |
| `sales/` · `hr/` | the sample data, **invented** — it ships, and git keeps it |
| `inbox/` · `deliverables/` · `journal/` | mount points: what comes in (under `run.sh` only), what goes out, what is written down |
| `.gitignore` | what git keeps out: what the team leaves in `inbox/`, `deliverables/` and `journal/`, each of the three held in git by its `.gitkeep` |

`run.sh` and `run.cmd` are written by `orkeon-bench scaffold` from `mounts.json`. You do **not** need
`orkeon-bench` to launch the team: the launcher calls `orkeon run` itself, and Orkeon Studio launches
the team from its card without it. It is needed only to **regenerate** the launchers and the card after
a change to `mounts.json`.

The crew's names are English: the agents `assistant`, `memory` and `historian`, the tasks `answer`,
`compact` and `writeMemory`, the sample folders `sales` and `hr`.

## 21. What a crew is

A crew is a folder Orkeon runs: a definition file, its own tools, and a `mounts.json` that says
which folders it may read and write. Under Teams, the host runs the crew named by
`Orkeon:Host:Crews[].Path` for the channel the message came from.

The crew described here is `assistant-teams-v2`: a front desk that answers an employee's question,
keeps a memory of each person, and books meetings.

## 22. The three agents

| Agent | Role | Tools |
|---|---|---|
| `assistant` | answers the employee, in English, with every figure computed by `aggregate` | 15 declared tools — 13 from Orkeon's catalogue and 2 from the `calendar` MCP server — plus `aggregate` and `memory` |
| `memory` | keeps one person's sheet inside a token budget | `relational_database_query`, plus `memory` |
| `historian` | appends the day's exchange, ingests it, and returns the reply | `file_read`, `file_write`, `relational_database_query`, `rag_ingest`, plus `memory` |

## 23. The three tasks, and their order

| # | Task | Agent | What it does |
|---|---|---|---|
| 1 | `compact` | `memory` | measures the person's sheet and compacts it if it is over budget |
| 2 | `answer` | `assistant` | answers, and writes the reply to `/journal/answer.md` |
| 3 | `writeMemory` | `historian` | appends the exchange to the day's history, ingests it into the RAG, and returns the reply |

The process is `sequential`, and the order is deliberate. `writeMemory` is declared **last**
because the crew's output is the last declared task's, not the last one to finish: the historian's
final message *is* the employee's reply. `compact` is declared **first** so the assistant reads
an already-compacted sheet.

## 24. The crew's own tools

Two tools are written in the crew, not taken from Orkeon's catalogue.

**`aggregate`** computes one figure on a CSV: group by a column or by its first N characters (the
month of a date), sum, mean, count, min or max, filter on a value or an interval, sort and take
the first or last N, and — with a second filter or a second file — the absolute gap and the
percentage. Its schema carries **scalars only**, deliberately: the model in use writes an object
argument as an unescaped string, which breaks argument parsing, and Orkeon then returns the whole
call under the key `_raw`. The adapter recomposes the objects the pure logic expects and replays a
badly serialised call, so it costs no model turn.

**`memory`** addresses one person's memory. It reads and writes nothing itself: it returns the
connection string, the table, the SQL to copy verbatim, the RAG collection and the history paths,
and the agents do the work through `relational_database_query`, `file_write` and `rag_ingest`. It
has three actions — `base`, `state`, `history` — and it refuses anything that is not an Entra
id as a badge, because the badge is the first line of the received message.

Two further tools, `availability` and `create_meeting`, are not Orkeon's and not the crew's: they
come from a **local MCP server** the daemon's settings declare. Booking a meeting needs real
mailboxes, so the server is a small Python program that holds the Graph credentials and exposes two
operations — read free/busy, create the event. Declare it beside the rest of the daemon's settings:

```json
{
  "MCP": {
    "Servers": {
      "calendar": {
        "Command": "python3",
        "Args": ["-I", "<your workshop>/host/mcp/calendar-server.py"],
        "Transport": "Stdio",
        "ConnectTimeout": "00:00:30",
        "CallTimeout": "00:01:00"
      }
    }
  }
}
```

The server is launched by the daemon, speaks over stdio, and its tool names — `availability`,
`create_meeting` — are the ones the agent's `.tools([...])` lists. `-I` is not decoration: it keeps
the interpreter from importing a module sitting in the current directory, which is what a file
dropped in an input folder would otherwise become.

**Where the block goes, and what happens without it.** It belongs in the settings file Orkeon reads
for the run — not in the crew. A team may carry its own, at
`<workshop>/settings/<slug>/appsettings.json`, which its launcher passes with `--settings`; without
one, the machine's settings are read. Put the block in a file Orkeon is not reading and the crew is
refused **at start, before any model call**:

```
Crew configuration references unknown tool(s): availability, create_meeting. Available tools: …
```

That message means the block is missing or in the wrong file — not that the tool names are
misspelt. `./run.sh --validate` loads the crew and resolves its tools without calling a model, so it
settles the question in a second; the same command is what tells you the crew is otherwise sound:

```
VALIDATION OK: …/crew/crew.ork.ts (agents=3, tasks=3, tools resolved=18, decision=unspecified)
```

Two things must be in place before that command can succeed.

The first is the path: replace `<your workshop>` in the settings file with the real one. Left as it
is, the MCP server cannot be started and the message names the unresolved path —
`can't open file '…/<your workshop>/host/mcp/calendar-server.py'`.

The second is `calendar-config.json`, next to `host/mcp/calendar-server.py` — copy
`calendar-config.example.json` and fill it in. Without it the MCP server exits at once and the
run stops on a message the server prints itself:

```
MCP server 'calendar' could not be connected: Transport disconnected: the MCP server exited with
code 1; its last line on stderr: Copy calendar-config.example.json to calendar-config.json, then fill
it in.
```

**In order, and the check at the end.** Both are one command, and the validation above is what proves
them:

```
cp <your workshop>/host/mcp/calendar-config.example.json <your workshop>/host/mcp/calendar-config.json
# then fill it in, and from the team folder:
./run.sh --validate
```

`VALIDATION OK` proves the MCP server started and answered — its two tool names resolved, so the block
is in the file Orkeon is reading and the config file is complete. Without the config file, the same
command stops on the message quoted above.

**`journal/rag.db` is created at the first run.** The RAG store is a SQLite file under `/journal`;
`run.sh` creates the folder, and Orkeon creates `rag.db` the first time it opens the store — measured,
not assumed: with the file removed, `./run.sh --validate` brings it back. There is nothing to prepare
by hand, and the folder ships with a `.gitkeep` only.

> ### Booking meetings: what it takes
>
> The two calendar tools come from a small MCP server, `host/mcp/calendar-server.py`, and its own header
> states what it needs. An Entra application in your tenant carrying **`Calendars.ReadWrite` as an
> *application* permission**, with consent granted — not a delegated one. The client secret is read
> from the environment variable **`ORKEON_TEAMS_APP_SECRET`**, never written to disk. The tenant, the
> application and the list of people come from `calendar-config.json`, which you copy from
> `calendar-config.example.json` and fill in.
>
> **Warning: as granted below, this permission opens every mailbox calendar of the tenant**, to read and
> to write. The list of people in `calendar-config.json` is a check made by our program: Microsoft does
> not know it, and whoever holds the client secret is not bound by it. On anything but a trial tenant,
> grant the permission through
> [the next section](#restrict-the-calendar-permission-to-named-mailboxes) **instead of** the clicks below.
>
> **The clicks, once.** `https://entra.microsoft.com` → **Identity** → **Applications** → **App
> registrations** → the application named after your bot, whose **Application (client) ID** is the
> **bot id** you copied at step 10 → **API permissions** → **+ Add a permission** → **Microsoft
> Graph** → **Application permissions** → tick **`Calendars.ReadWrite`** → **Add permissions**.
> The line arrives with **Application** in its *Type* column and *Not granted* under *Status*: click
> **Grant admin consent for \<your tenant\>**, confirm **Yes**, and the status turns to a green
> **Granted**.
>
> A *Delegated* `Calendars.ReadWrite` line does not do it. What matters is that the permission sits on
> the application your server signs in as — the bot's own, whose client id is the bot id and whose
> secret is in `ORKEON_TEAMS_APP_SECRET`. The campaign granted it on both applications, and the calendar
> tools still answered `401 invalid_client` / `AADSTS7000215` until the server was pointed at the
> bot's: the other one, the application behind the `chat_*` tools, is a public client in device-code
> flow and carries no usable secret.

### Restrict the calendar permission to named mailboxes

**The campaign did not play this step.** It ran on a trial tenant, with the tenant-wide permission. What
follows comes from Microsoft's page
[Role Based Access Control for Applications in Exchange Online](https://learn.microsoft.com/en-us/exchange/permissions-exo/application-rbac),
read on 2026-12-29. That mechanism replaces the older application access policies.

You need the **Exchange Administrator** role in Entra, or membership of **Organization Management** in
Exchange, and a PowerShell window:

```powershell
Install-Module -Name ExchangeOnlineManagement -Scope CurrentUser
Connect-ExchangeOnline

# 1. The mailboxes the bot may reach: the accounts of calendar-config.json, as direct members.
New-DistributionGroup -Name "Orkeon calendar" -Type Security -Members "<you>@<your-tenant>.onmicrosoft.com","<them>@<your-tenant>.onmicrosoft.com"

# 2. A scope that holds that group, and nothing else.
$group = (Get-Group -Identity "Orkeon calendar").DistinguishedName
New-ManagementScope -Name "Orkeon calendar scope" -RecipientRestrictionFilter "MemberOfGroup -eq '$group'"

# 3. The bot's application, made known to Exchange.
New-ServicePrincipal -AppId <bot id> -ObjectId <object id of the enterprise application> -DisplayName "Orkeon Host"

# 4. The permission, within the scope.
New-ManagementRoleAssignment -App <object id of the enterprise application> -Role "Application Calendars.ReadWrite" -CustomResourceScope "Orkeon calendar scope"
```

Read the object id in Entra under **Enterprise applications**, not under **App registrations**: the two
pages show different object ids for one application. Members of a nested group are out of scope.

**5. Remove the tenant-wide permission.** If `Calendars.ReadWrite` was already granted in Entra, revoke
its admin consent and remove it from the bot's **API permissions**. The two grants **add up**: as long as
the Entra one stands, the scope restricts nothing.

**6. Check both sides**, with a mailbox of the group and one outside it:

```powershell
Test-ServicePrincipalAuthorization -Identity <object id of the enterprise application> -Resource "<you>@<your-tenant>.onmicrosoft.com"
Test-ServicePrincipalAuthorization -Identity <object id of the enterprise application> -Resource "<someone outside the group>@<your-tenant>.onmicrosoft.com"
```

`InScope` must read `True` for the first and `False` for the second. This command does not see the
permissions granted in Entra: it does not prove that step 5 was done. The change can take from 30 minutes
to 2 hours to reach the running application; the test command does not wait for it. Then ask the bot for
someone's availability: that is the check that the calendar tools still work under the restricted
permission.

## 25. The memory, person by person

**What it is for.** Without a memory, the bot is a stranger at every message: you explain your job on
Monday, and on Tuesday you explain it again. With one, each person has a file the bot opens *before*
it answers — what they asked last time, what it answered, what they are responsible for — so the
second question starts where the first one stopped. And each file is separate: two employees asking
the same question never see each other's answers.

**Why three pieces rather than one.**

| Piece | What it holds | Who touches it |
|---|---|---|
| the **sheet** | a short profile of one person, capped at 600 tokens | `assistant` reads and updates it, the `compact` task shortens it |
| the **history** | one markdown file per person per day, appended, never rewritten | `historian` writes it |
| the **index** | the history, ingested so it can be *searched* instead of re-read | `historian` ingests it |

The sheet is what travels inside every prompt, so it has to stay short. The history is what has to
stay complete, so it never travels whole — only the passages a search brings back. One file could
not be both, which is why there are two.

**Who does what: one tool, one task, one agent.**

- The **`memory` tool** is the key, and it reads and writes nothing itself. Give it the badge and it hands
  back the connection string, the table name, the three SQL statements to copy verbatim, that
  person's RAG collection and the path of their history. The agent copies them; it never composes a
  query or a path of its own. That is what keeps an injected message from making it read or write
  somewhere else.
- The **`compact` task** is what keeps the sheet short. It measures it with `SELECT LENGTH(content)`
  instead of reading it, which is cheaper, and rewrites it only once it goes over the threshold.
- The **`historian` agent** is what makes the memory outlive the day. It appends the exchange to the day's file
  and ingests it, so a day that already holds three exchanges gains a fourth without the first three
  being rewritten.

**The badge** is the person's Entra object id, read from the first line of the message Teams
delivers — never a name, never an address, so nothing depends on how someone spells themselves. It
is also the name of the RAG collection, which is why two people's memories cannot mix: the partition
is not an instruction given to the model, it is the key of the store.

**That first line is not there by default.** Released Orkeon compares the badge against the
allow-list and then drops it: the crew is handed the text alone. `memory` then receives the
question where it expects a badge, answers `valid: false`, and the crew answers with no memory —
it still answers, its guard-rails say so. The badge reaches the crew only with the patch that
ships in `host/`, built by `host/rebuild.sh` ([01](01-bot-in-teams.md), step 17). Nothing else in
the crew depends on it.

**What is measured, and what is not.** Writing, keeping, partitioning and read-back are all measured,
the last of them on 2026-12-11. That evening a run wrote the day's history in a single `append`
(1 538 → 3 777 bytes) and ingested it in its own turn, three seconds after the write: the store
grew from 69 632 to 81 920 bytes, fourteen passages for one badge and six for the other. Two
people talking to the same bot leave two rows in the sheet and two separate collections, and the
partition holds **when read as it does when written**: a query aimed at one badge's collection
returned three passages, all of them that badge's, across two different days. What is **not**
measured is the crew *deciding* to look. The assistant has never called `rag_search` on its own —
neither on 2026-12-10 nor on 2026-12-11 — and `rag_search` leaves no trace in the store (`access_count`
is zero before and after), so no archive can settle it. The memory serves when it is asked; the
asking is the test that remains. All of this was measured on the French original of the crew.

**Before the first run.** One script creates the database and its `sheet` table, and prints the path
to paste into `crew/tools/memory/domain.ts` as `MEMORY_STORE`:

```
bash <your workshop>/teams/<slug>/prepare-memory-store.sh
```

It is idempotent, and `prepare-memory-store.sh <path> --reset` erases the database alone — never the history. The check that it
worked is the last three lines it prints: `database ready: … (N bytes)`, `tables: ['sheet']`,
`history: …`. Without it the crew still starts and answers; the memory simply has nowhere to be
written. That path is a **real** path, not a virtual one — measured on 2026-12-10: `Data Source=/journal/memory.db` answers
`SQLite Error 14: unable to open database file`, where the filesystem path opens the database and
returns its rows. The relational tool does not go through Orkeon's virtual filesystem, unlike
`file_read` and `file_write`.

## 26. The mount points

Five, declared in `mounts.json`:

| Virtual root | Access | Role | What it holds |
|---|---|---|---|
| `/sales` | read-only | inputs | the sales and customer files |
| `/hr` | read-only | inputs | staff files |
| `/inbox` | read/write | inputs | under `run.sh`: the question, `message.txt`, and its attachments |
| `/deliverables` | read/write | deliverables | the file the assistant produces and hands back |
| `/journal` | read/write | state | the trace of what the assistant answered |

`run.sh` mounts the five. **The daemon does not read `mounts.json`**: it mounts what
`Orkeon:Host:Crews[].Mounts` lists ([01](01-bot-in-teams.md), step 16), that is the same folders
**without `/inbox`**, because under Teams `/inbox` belongs to the conversation (step 27).

`/sales` and `/hr` are read-only in both cases. Asked to file a document there, the crew says it cannot
write in those folders and offers to read the file where it is.

## 27. Exchanging files with the bot

The bot can take a file from you and give one back. Three pieces make that work, and only the first
is the crew's.

**The host's file conversation.** `Orkeon:Host:Files:Enabled` — `false` by default — gives each
conversation two folders of its own — `/inbox`, read-only, and `/outbox`, read-write — and the commands
`/files`, `/get` and `/put`. The host creates them per conversation, under `Orkeon:Host:Files:Root`
(default `conversations`); they are never declared as mounts, and the host refuses to start a crew
granted either name. The `inbox/` folder the example ships serves `run.sh` only. In Teams a command is the **whole message** — the bot has no slash-command menu
of its own — so `/files` alone, with nothing else in the message, is the command.

**The crew's own folders.** A `crew.files.yaml` beside the crew's entry point names the folders of
the crew the conversation may reach, and in which direction:

```yaml
files:
  - { path: /deliverables, download: true, upload: false }
```

`upload: true` lets a person put a file into that folder; `download: true` lets them take one out. A
path with neither opens nothing. The host judges these against the mounts when it serves the crew,
and refuses the lot — not just the bad one — for a folder under no mount, one whose mount does not
grant the right, `/inbox`, `/outbox`, `/crews`, or one that reaches a crew's definition. `/inbox` and
`/outbox` need no line here: the host opens them itself.

**The gesture.** The employee attaches a file to an ordinary message, with no command; it lands in
`/inbox`. `/put <folder>` is for something else — leaving a file in a folder the crew opens to upload —
and this crew opens none. The crew reads the file and writes its answer; what it wants to hand back it writes under `/outbox`, then attaches with `chat_attach`.
`chat_attach` reaches the conversation this run answers and no other, and a file must be under
`/outbox` or under a folder the crew opens to download — anywhere else, the call fails.

Four behaviours, measured during the campaign:

- `/files` lists `/outbox` and `/inbox`. Measured on 2026-12-07.
- `/get /outbox/<name>` delivers the file, and Teams asks the person to authorise it with its own
  consent card. On 2026-12-07 at 18:49 the command left at `18:49:08`, the consent arrived at
  `18:49:14` (`fileConsent/invoke consent=True`), and the file downloaded. That day the card
  rendered badly — Teams showed *Card - access it on https://go.skype.com/cards.unsupported*
  instead of the card — while working all the same; on 2026-12-16 it rendered properly. The
  rendering is Teams' and it has varied: do not read a bad one as a failure, and promise neither.
- **`/outbox` is per conversation and can be empty at the start of a session.** The host keeps a
  conversation's files relative to its working directory, so a daemon restarted elsewhere starts
  from nothing. Measured on the morning of 2026-12-08: the three files and the image of the day
  before were gone. Send an ordinary message first — that run is what writes `/outbox/answer.md`.
- `/get` is refused **in a channel**: *In Teams, files are exchanged in the personal chat with the bot
  only*. The demonstration's test 12 ran it there.

The consent card Teams posts for a file, with its name and its size:

![The file consent card as Teams renders it: the file's name and size, and the *Allow* / *Decline* pair.](images/03-file-consent-card.webp)

The file consent card as Teams renders it: the file's name and size, and the *Allow* / *Decline* pair.

:::row
images/17-asking-for-a-link.webp | A request for a file, and the consent card that comes back before anything reaches OneDrive.
images/18-the-figures-in-the-channel.webp | The answer with the November figures, and the file it produced, in the private conversation.
:::

All of this works **without a certificate until 2027-03-01**. From that date the host needs a certificate
and a permission in the app's manifest, whatever the folder: [01](01-bot-in-teams.md), step 16.

---

**Next:** [04 — what was measured](04-test-report-and-limits.md)
**Back to:** [00 — start here](00-start-here.md)
