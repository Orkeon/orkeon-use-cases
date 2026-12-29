# 01 — Teams

The use cases whose integration platform is **Microsoft Teams**: an Orkeon crew behind a bot the
employee already talks to, in a channel of their own tenant. The employee writes where they already
work, and the answer comes back there.

**Runner**: `./run.sh` — the use case's own launcher, shipped beside its `mounts.json`

## What the platform brings

| | |
|---|---|
| Where the user writes | a channel of a Microsoft Teams tenant, where the bot has been added |
| What answers | the use case's crew, run by the Orkeon host that receives the Teams messages and posts the answer back |
| What the use case ships for it | `teams-app/` — the application package: manifest example, icons, packaging script — and `host/` — the host's patch, its settings example, its launchers |
| What the tenant must grant | the bot's registration, the permissions the crew's tools need, and a licence for each account that talks to it |

The bot is Teams-managed: no Azure Bot resource and no Azure subscription are needed. The guide
takes a reader through the tenant end to end — [`docs/guides/teams/`](../../docs/guides/teams/README.md), and its
[06-the-demo.md](../../docs/guides/teams/06-the-demo.md) for the demonstration, once the tenant is set up.

## The use cases

| # | Use case | What it does |
|---|---|---|
| 01 | [Front desk assistant](01-teams-bot/) | the employee writes their request in the channel; the assistant answers with every figure computed by a deterministic tool, and the employee can drop off a file and receive one |

## Running one

```sh
cd examples/01-teams/01-teams-bot
./run.sh --validate        # loads the crew and resolves its tools, with no model call
./run.sh -v 2              # a real run
```

Read the use case's README first: it says what has to exist before that command works — a settings
file, the calendar MCP server, and the memory database prepared once. `--validate` is the check to
run after any change: it answers before the first model call.
