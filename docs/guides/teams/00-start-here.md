# Start here

Three readers, one guide. Someone who wants a bot that answers in Teams and has never opened Entra. A
developer who wants to plug an Orkeon crew into it. A reader who wants the measurements and the limits,
and will skip the clicks.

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

```mermaid
flowchart LR
  A["01 · a bot in Teams"] --> B["02 · the chat_* tools<br/>optional"]
  A --> C["03 · the crew and the memory"]
  D["04 · what was measured<br/>read on its own"]
```

02 builds on 01: both use the same Entra application, so doing 01 first costs nothing extra. 03 does
not need 02 — the crew answers without the `chat_*` tools.

## How it fits together

The whole chain, from the employee's message to the reply in the same thread. None of it is
Azure-specific: the bot is Teams-managed, and the public endpoint is a tunnel.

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

The three tasks run in the order they are declared, and that order is not cosmetic: the crew's output
is the **last declared** task's, so the historian's final message is the reply the employee reads. The
order of the agents, their tools and the five mount points are in 03, steps 22 to 26.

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

## Prerequisites

- the **.NET SDK**: Orkeon is a .NET tool, and step 17 builds the patched host with it;
- Orkeon's CLI on your `PATH` (`dotnet tool install --global Orkeon.Scripting.Cli`);
- **esbuild** (`npm install -g esbuild`, which needs Node.js): it compiles the crew's TypeScript;
- **Bash**, **Git**, **Python 3** and **`cloudflared`**;
- a Microsoft 365 tenant with Teams, and an administrator on it;
- a machine that can run the daemon continuously while the bot is in use.

One Windows machine for step 15, and one Linux or macOS machine for steps 16 to 20 — or a single
Windows machine with WSL. [01](01-bot-in-teams.md) gives the full list, with the links and the
check for each.

## The captures

Fifteen captures, and each one comes from the campaign's own raw material. The campaign holds **291**;
these fifteen are the ones the guide cites, cropped to what they show and masked — no tenant address, no
tunnel address, no application identifier, no person's name and no initials in an avatar; a placeholder
such as `<a colleague>` stands where a name was. The raw captures themselves are not published.

| In `images/` | What it shows |
|---|---|
| `02-bot-teams-configure.webp` | the bot's **Configure** page: the delivery method, and the endpoint address, shown as a placeholder |
| `03-file-consent-card.webp` | the **file consent card**, with *Allow* and *Decline*; this offer was declined |
| `04-answer-in-the-channel.webp` | the crew's answer in the channel thread: what the five customers owe, from `customers.csv` |
| `05-add-the-bot-to-the-channel.webp` | the `@` list in the message box — *Add an agent to the channel* is Teams' own wording |
| `14-live-tunnel.webp` | the tunnel's address, the check that the portal holds the same one, and the 401 proving the endpoint is alive |
| `15-what-the-bot-can-do.webp` | the bot's greeting in the private conversation, and above it what it answers when asked to search the web |
| `16-addressing-the-bot.webp` | how you call it: type `@orke` in the message box and pick **Orkeon Host** |
| `17-asking-for-a-link.webp` | a request for a file, and the consent card that comes back before anything reaches OneDrive |
| `18-the-figures-in-the-channel.webp` | the answer with the November figures, and the file it produced, in the **private conversation** |
| `19-the-host-log.webp` | the daemon's terminal when something is wrong: `530`, the tunnel is not reaching the daemon |
| `20-sign-in-with-a-code.webp` | the sign-in with a code, for a machine with no browser session |
| `21-register-the-application.webp` | **Register an application** in Entra: the name, and the supported account types |
| `22-request-a-permission.webp` | **Request API permissions**: Microsoft Graph, delegated or application |
| `23-the-granted-permissions.webp` | the granted permissions, and the **Grant admin consent** button beside them |
| `24-the-trial-subscription.webp` | the **Microsoft 365 Business Standard** trial the campaign ran on |

The guide carries **15** captures. The rest of the campaign's screenshots are not published.

## What this guide was built with

The crew and this guide were written with **Claude Code**, and the crew runs on **Orkeon 1.5.0**. The
model is served through **Mammouth** (`https://api.mammouth.ai/v1`), with **DeepSeek**
(`deepseek-v4.1-flash`) as the model; the key is read from the environment variable
`ANTHROPIC_AUTH_TOKEN`. That is the author's choice, not a requirement: the example settings files hold
placeholders for the endpoint and the model, and you may point `Llm` at any OpenAI-compatible endpoint.

During the campaign the same settings first pointed at OpenRouter, and moved to Mammouth when those
credits ran out. The crew did not change.

**Where to get Orkeon.** The product is at <https://github.com/Orkeon/orkeon>, and its documentation
at <https://orkeon.github.io/orkeon/>. The workshop this guide and its crew come from is
at <https://github.com/Orkeon/orkeon-workshop>.

## Cautions

The guide was validated on a trial tenant, not a production one. Step 6 lowers the tenant's protection:
read *Security defaults: what you are trading* in
[04](04-test-report-and-limits.md#security-defaults-what-you-are-trading) before you touch it. Step 9
opens the meeting transcripts to the Graph API, tenant-wide.

Step 24 can give the calendar server access to **every** mailbox calendar of the tenant: read
[its warning](03-crew-and-memory.md#restrict-the-calendar-permission-to-named-mailboxes) before you grant
the permission.

The guide has never been followed on a clean machine: nobody has yet proved the list in *Prerequisites*
by starting from nothing. If a step fails while installing a tool, look there first.

## Glossary

### Microsoft

- **Tenant**: your organisation's own space in Microsoft 365. Users, licences and apps all live inside it. It is identified by a *tenant ID* (a long identifier) and a domain such as `something.onmicrosoft.com`.
- **Microsoft Entra ID (Entra)**: Microsoft's identity service. This is where you register applications and manage users, permissions and sign-in rules. It used to be called Azure Active Directory.
- **App registration**: the declaration of an application in Entra so that it can sign in and ask for permissions.
- **Microsoft Graph**: the interface through which programs read and write Microsoft 365 data such as Teams messages, calendars and files.
- **Delegated permission**: a permission an application uses on behalf of a person who is signed in.
- **Admin consent**: an administrator's approval of the permissions an application asks for. Several steps cannot be done without it.
- **Security defaults**: a set of basic protections Entra switches on for a tenant, such as mandatory two-step sign-in. Step 6 switches them off on a trial tenant; read the warning in the guide before doing so.
- **MFA (multi-factor authentication)**: a second check at sign-in, for example a code from your phone.
- **Device-code sign-in**: signing in by typing a short code, displayed in the terminal, on a Microsoft web page.
- **Client secret**: an application's password. It is shown once, then kept in an environment variable, never in a file.
- **GUID / object ID**: a 36-character identifier. The *object ID* identifies one user in Entra.
- **Teams app package / manifest**: a zip file holding `manifest.json` and two icons. It describes your app to Teams.

### Connecting the bot

- **Bot (Teams)**: an app you can message or `@`-mention in Teams. In this guide it is created in the Teams developer portal.
- **Messaging endpoint**: the public HTTPS address Microsoft calls to deliver Teams messages to your bot.
- **Tunnel (`cloudflared`)**: a relay that gives your own machine a public HTTPS address. The free quick tunnel changes address at every start.
- **Thread**: the chain of replies under a message in a Teams channel. The bot answers inside it.

### Orkeon

- **Crew**: a team of agents, each with a role, and the tasks they carry out together. Orkeon runs it.
- **Host / daemon (`orkeon-host`)**: the Orkeon background service that listens to Teams and runs the crew for each message.
- **Mount point**: a folder an agent may reach, declared with read-only or read-write rights. The agent sees virtual paths such as `/sales`, never the real disk.
- **MCP (Model Context Protocol)**: a standard way to give an agent tools through a separate small server. The calendar server of this guide works that way.
- **RAG**: indexing documents or history so that an agent can search for the relevant passages instead of rereading everything.
- **Token**: the unit in which a language model counts text, roughly a fragment of a word. The memory sheet is capped at 600 tokens.
- **Badge**: in this guide, a person's Entra object ID, used as the key that keeps each person's memory separate.
- **Memory sheet**: the short profile the bot keeps for each person and reads before answering.
- **Compaction**: shortening a person's memory sheet when it exceeds its budget.
- **Prompt injection**: text, often hidden in a message or file, that tries to make an agent ignore its rules.

## Language

**The crew you install answers in English**, whatever the language of the question. It writes figures as
`45 590 €`, with a space between thousands and a decimal point, and dates as `YYYY-MM-DD`.

**The campaign was played in French.** Its crew was written for French-speaking colleagues and answered
them in French: every measurement, cost and duration in this guide comes from those runs. The prompts
were translated afterwards, and a few instructions were corrected on the way — the output language, the
calendar, the read-only folders. **The shipped crew has not been run against a tenant yet**: read this
guide as the English account of a French measurement, not as a new one.

The captures come from those same French runs. Where a conversation reads in English, the Teams client
translated the crew's answer at display, or the text was replaced in the image.

**The text inside the images is translated in the images**: the few French words the captures carried — a
button, a channel name, a file card — are replaced by English. A published capture is therefore
retouched: it shows what the screen said, in English, and not the pixels the campaign recorded.

What is still French, and why each stays:

| Where | What is French | Why it stays |
|---|---|---|
| the sample data | the invented names of people, companies and towns (`Nîmes`, `Rouvier Antoine`, `Mairie de Sernhac`) | proper names, left as they were written |
| the register, [07](07-controls.md) | the control ids `FICHE-*` (*fiche*, a sheet) and `HORS-*` (*hors plan*, outside the plan) | codes the campaign's records are keyed on |
| the campaign's tenant | the private channel `pilotage` (steering) | the name Teams shows |

**Everything else is in English, quotations and captures included**: what an interface displayed,
what a tool answered and what a message said are translated like the rest of the prose, and no
French original is kept beside them.

**The campaign's logs and screenshots are not published.** What this guide says was measured is the
campaign's own report. To check a line, repeat the control on your tenant:
[07](07-controls.md) says what was done and what was expected.

**A translated answer may come from Teams, not from the crew.** If your Teams client is set to another
display language, it may show you the crew's English answer — and your own message — translated. Every
message carries a **Translate** action, beside it and under **Translation** in its `⋯` menu. Read the
original there before concluding that the crew changed language.
