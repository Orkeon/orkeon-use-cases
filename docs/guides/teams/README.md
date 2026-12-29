# Putting an Orkeon crew inside Microsoft Teams

A recipe that works, written from a campaign that ran on a real Microsoft 365 tenant in November and
December 2026. Every step was performed. Only the path that produced a bot answering in a Teams channel
is here; what went wrong on the way is at the end, in
[04](04-test-report-and-limits.md#the-problems-we-hit).

**No Azure subscription and no credit card are needed.** The bot is created in the Teams developer
portal, and the public HTTPS endpoint is a free, account-less tunnel. This is worth saying first,
because the Orkeon documentation describes an Azure Bot resource that you do not need: a
Teams-managed bot replaces it entirely.

Every identifier in this document is a placeholder. Yours are different, and none of them belongs in a
public repository.

Written for Orkeon 1.5.0 — and for the patched host that step 17 builds: no published release
carries that fix yet.

## What it looks like

:::row
images/18-the-figures-in-the-channel.webp | The November figures, computed from a CSV the crew read, and the file behind them. This one is the **private conversation**: Teams passes no file in a channel.
images/03-file-consent-card.webp | Before a file reaches your OneDrive, Teams asks: the **file consent card**, with *Allow* and *Decline* — Teams' own card, not a message.
images/02-bot-teams-configure.webp | **No Azure.** The bot is Teams-managed; the developer portal holds its delivery method and the tunnel's address as its endpoint.
:::

A crew that answers in a channel from the CSV files it reads, keeps one memory per person, and asks
before it puts a file into anyone's OneDrive. The rest of the captures — fifteen in all, each taken
during the campaign, then masked and relabelled in English — are in [`images/`](#what-is-in-this-folder), and the ones that document a step
are cited at that step.

## How it fits together

From the employee's message to the reply in the same thread. Nothing here is Azure-specific: the bot is
Teams-managed, and the public endpoint is a tunnel.

```mermaid
flowchart TB
  EMP["The employee<br/>a channel, or a personal conversation"]

  subgraph TENANT["the Microsoft 365 tenant"]
    BOT["the bot, Orkeon Host<br/>a Teams-managed bot, no Azure Bot resource"]
    GRAPH["Microsoft Graph"]
  end

  subgraph MACHINE["the machine that runs the crew"]
    TUNNEL["cloudflared<br/>https://xxx-xxx-xxx-xxxx.trycloudflare.com/api/messages"]
    HOST["the daemon, orkeon-host<br/>localhost:3978 · one thread = one run"]
    subgraph CREW["the crew, assistant-teams-v2 · sequential"]
      T1["1 · compact<br/>memory"]
      T2["2 · answer<br/>assistant"]
      T3["3 · writeMemory<br/>historian"]
    end
    CALENDAR["the calendar MCP server<br/>availability · create_meeting"]
    STORE["/sales · /hr · /deliverables · /journal<br/>the conversation's own /inbox and /outbox<br/>rag.db, one collection per person"]
  end

  EMP --> BOT
  BOT -->|"POST /api/messages"| TUNNEL
  TUNNEL --> HOST
  HOST --> CREW
  T1 --> T2 --> T3
  T2 -->|"13 Orkeon tools, the chat_* ones included"| GRAPH
  T2 --> STORE
  T3 --> STORE
  HOST --> CALENDAR
  CALENDAR --> GRAPH
  T3 -->|"the reply, sent back into the thread"| HOST
```

The crew's names are English, like the rest of the guide: the agents `assistant`, `memory` and
`historian`, the tasks `answer`, `compact` and `writeMemory`.
[00](00-start-here.md#language) says what is not translated, and why.

## The figures, and what they are worth

| | |
|---|---|
| Controls in the campaign's test plan | **96** |
| Established | **94**, plus **2** out of reach in this container |
| Verdict on each, read one by one | **73** `OK` · **9** `gap` · **3** `defect` · **4** `in part` · **2** `not testable` · **3** `already there` · **1** a tool to write · **1** not a test |
| How each was established | **64** played against the real tenant · **5** played offline, without reaching the tenant · **23** read in the code or the documentation · **2** half and half · **2** not a test |
| Captures published with this guide | **15** |

*A tool to write* is the register's label for one line: Teams allows the operation, and the Orkeon tool
for it is not built yet. *Played* covers two states of the register, `run` — against the real tenant —
and `run offline` — a real execution of Orkeon that never reached the tenant.
The logs and the other screenshots are not published: these figures are the campaign's own report.

**None of this is a success rate.** `done` means "the answer is established", not "it works": a control
is `done` also when its verdict is a `gap` between the documentation and the binary, or a `defect`
nobody had written down. And **63 of the 96 lines come from a plan written before the tests** — the
other 33 were added as the campaign met them. The line-by-line table is [07](07-controls.md); the measurements and the list of what the bot cannot do
are in [04](04-test-report-and-limits.md).

## Which path to take

| I want… | Read | Time |
|---|---|---|
| A bot that answers in a Teams channel | [01](01-bot-in-teams.md) | half a day |
| My agents to read and write in Teams under my name | [02](02-agent-tools-chat.md), after 01 | 1–2 hours |
| To understand and adapt the crew and the memory | [03](03-crew-and-memory.md) | 1–2 hours |
| To know what was tested and what is missing | [04](04-test-report-and-limits.md) | reading only |
| To see the demonstration, test by test, and its figures | [06](06-the-demo.md) | reading only |
| The 96 controls one by one, with the verdict on each | [07](07-controls.md) | reading only |

The times are estimates, not measurements: the campaign never timed a path from end to end. The one
wait it did record is the tenant's own — about ten minutes (01, step 1).

[00-start-here.md](00-start-here.md) holds the paths, the prerequisites, the glossary and the
language of the crew. [06-the-demo.md](06-the-demo.md) is the demonstration itself: the fifteen tests
of the first part, the eighteen steps of the developer's, the reference figures to check, and what the
demonstration does not prove.

> ### Not production-ready
> The campaign measured a working integration, not a hardened one. What it wrote down, with the test
> that found it: a reply is **lost silently** when the bot has lost its right to write (`B-4`, `X-3`); a
> **76 000-character** message goes through whole (`X-2`); tool arguments are journalled **verbatim**
> (`T-3`); an interrupted run is **never picked up** (`X-4`, `B-5`); the date is **injected nowhere**
> (`X-5`). Teams roles and Entra groups are **not usable** — bare GUIDs, no identity tool (`S-4`,
> `M-6`) — and the endpoint is a **development tunnel**, not a published bot. The full list, with what
> you get for each, is [04 § What it cannot do](04-test-report-and-limits.md#what-it-cannot-do).

```
VERIFIED_ON
  Orkeon 1.5.0 · crew assistant-teams-v2 · a Microsoft 365 tenant, November–December 2026
  96 controls, one by one ......... 07-controls.md
  measurements, and the limits .... 04-test-report-and-limits.md
  the demonstration ............... 06-the-demo.md
```

## What is in this folder

```
.
├── README.md                     this page
├── 00-start-here.md              three paths, prerequisites, glossary
├── 01-bot-in-teams.md            steps 1-2 and 10-20: the bot that answers
├── 02-agent-tools-chat.md        steps 3-9: the chat_* tools (optional)
├── 03-crew-and-memory.md         steps 21-27: the crew and the per-person memory
├── 04-test-report-and-limits.md  what was measured, what it cannot do
├── 05-possible-uses.md           what else a crew like this could do
├── 06-the-demo.md                the two demonstrations, test by test
├── 07-controls.md                the 96 controls, with the verdict on each
└── images/                       the 15 captures the guide cites
```

The chapters above are the source. The single-document guide, `guide.md`, is a **build product**:
`scripts/build-guide.py` assembles it from the chapters in their reading order, and its `--check` mode
fails the build when the two disagree — so the one-page guide cannot drift from what it is built out
of. Never edit `guide.md` by hand: the edit is lost at the next run, and the run is what the checks
run.

Each capture was taken during the campaign, then cropped, masked and relabelled in English. The list is at
the end of [00](00-start-here.md#the-captures).

## The crew

The crew this guide walks through sits beside the guide, as an example of the repository:

```
examples/01-teams/01-teams-bot/
├── crew/                                          the crew: agents, tasks, its own tools
├── host/                                          the daemon, its launchers and the calendar MCP server
├── teams-app/                                     the Teams app package of step 14, to fill in
├── sales/  hr/  inbox/  deliverables/  journal/   the crew's five mount folders
├── typings/                                       Orkeon's own type declarations
└── mounts.json  team.json  run.sh  run.cmd  README.md  settings.example.json  tsconfig.json
```

The manifest checker and the guide builder are at the root of the repository, under `scripts/`.

## Your workshop

The crew does not run straight out of this repository: it needs a settings file, a memory database, the
calendar server's configuration and, under Teams, the patched host.
[01, step 17](01-bot-in-teams.md#17-start-the-daemon-and-the-tunnel) gives the commands.

The launchers look for a settings file named after the folder that holds the crew. Copy the example
into `teams/`, rename it, and give the settings file the same name:

```
<your workshop>/
├── teams/<slug>/                        the example, copied here and renamed
├── settings/<slug>/appsettings.json     the file run.sh reads
└── host/                                the daemon and the calendar MCP server
```

`teams/<slug>/run.sh` reads `<your workshop>/settings/<name of the folder>/appsettings.json`. With no
such file, Orkeon falls back to the machine's own settings.

## What this guide was built with

Written with **Claude Code**; the crew runs on **Orkeon 1.5.0**, with the model served through
**Mammouth** (`https://api.mammouth.ai/v1`) as **DeepSeek** (`deepseek-v4.1-flash`). During the campaign
the same settings first pointed at OpenRouter and moved to Mammouth when those credits ran out.

- Orkeon: <https://github.com/Orkeon/orkeon>
- The workshop this guide and its crew come from: <https://github.com/Orkeon/orkeon-workshop>
