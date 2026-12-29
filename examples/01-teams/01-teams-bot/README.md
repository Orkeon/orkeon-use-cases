# Orkeon front desk assistant

A single entry point for employees: they write their request in the channel where they already talk
to the bot, and the assistant answers there, in English. The figures are **computed by a
deterministic tool**, never estimated; the employee can **drop off** a file and **receive** one.

The folder carries everything that belongs to the crew: copy it into `<your workshop>/teams/`, then
follow the four setup steps under [What it takes to run it](#what-it-takes-to-run-it). The sample
dataset is in `sales/` and `hr/`. This crew descends from the French one that ran the campaign, with
the same tools. Its prompts were translated, then corrected: it answers in English, it no longer
files documents into `/sales` or `/hr`, and it no longer denies having a calendar. **This version
has not been re-run against Teams**
([ADR-001](https://github.com/Orkeon/orkeon-use-cases/blob/main/docs/adr/ADR-001-english-only.md)).

**Rename it on arrival** — `teams/assistant-teams-v2/`, say. The folder's name is what the launchers
look for: `run.sh` reads `<your workshop>/settings/<name of the folder>/appsettings.json`, so the
folder and the settings file must carry the same name. We call it `<slug>` below.

## The three agents

| Agent | Role | Tools |
|---|---|---|
| `assistant` | answers the employee, in English, with every figure coming from `aggregate` | 15 tools declared — 13 from the Orkeon catalogue and 2 from the `calendar` MCP server — plus `aggregate` and `memory` |
| `memory` | keeps one person's memory sheet within a token budget | `relational_database_query`, plus `memory` |
| `historian` | appends the day's exchange, ingests it, and returns the answer | `file_read`, `file_write`, `relational_database_query`, `rag_ingest`, plus `memory` |

None of the three delegates: `.allowDelegation(false)`.

## The three tasks

| # | Task | Agent | What it does |
|---|---|---|---|
| 1 | `compact` | `memory` | measures the sheet, rewrites it under 600 tokens if it goes past 450 |
| 2 | `answer` | `assistant` | answers, and writes the answer to `/journal/answer.md` |
| 3 | `writeMemory` | `historian` | appends the day's exchange to the history, ingests it, and returns the answer word for word |

`process("sequential")`: the order is the table's, and one conversational turn is not split across two model
calls.

## The mount points

Five, declared in `mounts.json` and repeated in `team.json`:

| Virtual root | Access | Role | What it carries |
|---|---|---|---|
| `/sales` | read | inputs | the sales and the customers — `sales/` |
| `/hr` | read | inputs | the staff files — `hr/` |
| `/inbox` | read/write | inputs | what the employee drops off: `message.txt` and its attachments. In Teams the host provides this folder itself, one per conversation |
| `/deliverables` | read/write | deliverables | the file the assistant produces and hands back |
| `/journal` | read/write | state | the trace of what the assistant answered |

The first two point at the sample folders shipped with the team. To work on your own files, change
their `default` in `mounts.json`, then regenerate `team.json`, `run.sh` and `run.cmd` — the scaffolder
runs in an Orkeon workshop, as `examples/README.md` says. Do not edit those three files by hand.

## What it takes to run it

Bash (WSL on Windows: the preparation and host scripts have no Windows version), Python 3, the
`orkeon` CLI, and [esbuild](https://esbuild.github.io), which Orkeon uses to load a TypeScript crew. The Teams host also needs the .NET SDK, to build its patched binary once, and
`cloudflared`. Then:

1. **The memory database, prepared once.** `./prepare-memory-store.sh` creates `journal/memory.db`
   and its `sheet` table — the crew cannot do it itself, Orkeon refuses `CREATE` to the relational
   tool. The script prints the path to copy into `crew/tools/memory/domain.ts`, constant
   `MEMORY_STORE`: **it is a real path**, not a virtual one, and the two must be identical. Without
   this step the crew starts, but each person's sheet has nowhere to be written.
2. **A settings file that declares the `calendar` MCP server.** The `availability` and
   `create_meeting` tools do not come from the Orkeon catalogue: without that block, Orkeon refuses
   the crew at start-up, before any model call — `Crew configuration references unknown tool(s)`.
   `settings.example.json` is the template; it goes to
   `<your workshop>/settings/<slug>/appsettings.json`.
3. **The MCP server itself**, `host/mcp/calendar-server.py`, with its `calendar-config.json` filled in.
4. **A reachable model**, declared in the `Llm` section of the same settings file.

## Running it

```sh
./run.sh --validate        # loads the crew and resolves its tools, with no model call
./run.sh -v 2              # a real run
```

`--validate` must answer `VALIDATION OK … (agents=3, tasks=3, tools resolved=18)`.

## What the crew does not do

- **No search engine.** Only `web_scrape` or `http_api`, on an address the employee names.
- **Nothing is sent to anyone else**, with one exception: `create_meeting` makes Microsoft invite the
  people named. `chat_attach` posts a file, only into the conversation it was asked in.
- **No calendar of its own**: meetings go through the two MCP tools, and `create_meeting`
  is called only after an explicit agreement on a precise slot.
- **No SQL composed by the model**: only the queries the `memory` tool handed it,
  copied word for word.
- **No `shell_command`** declared by any agent.

The detail of each rule, and what was measured, is in [the guide](https://github.com/Orkeon/orkeon-use-cases/blob/main/docs/guides/teams/README.md).
