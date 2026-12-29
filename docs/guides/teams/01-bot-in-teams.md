# A bot in Teams

For a reader who wants a bot that answers in a Teams channel. You finish with a bot you address with
`@`, running an Orkeon crew, answering in the thread under your message. You need a Microsoft 365
tenant with Teams and administrator rights on it. This is the main path; [02](02-agent-tools-chat.md)
adds the `chat_*` tools on top of it.


## What you end up with

A bot in a Teams channel that you address with `@`. It reads your message, runs an Orkeon crew,
and answers in the thread under your message.

There are two independent things called "Teams" in Orkeon, and it pays to keep them apart:

| | **Part A — the `chat_*` tools** | **Part B — the Teams channel of the host** |
|---|---|---|
| Setting | `Orkeon:Tools:Chat` | `Orkeon:Host:Teams` |
| Who talks | your agent, through a tool, during a run | a person, in Teams, to your crew |
| What it needs | an Entra application and a Teams licence | the same, plus a bot and a public HTTPS endpoint |
| Setup weight | light | the bulk of this guide |

Both share the same Entra application, so doing A first costs nothing extra and saves a step. This
guide covers both, then the crew that answers.

## Before you start

Two environments, in practice. **Step 15 runs on Windows**: the PowerShell Teams module has no Linux or
macOS build. **Steps 16 to 20 run on Linux or macOS**: the scripts of `host/` are Bash and use `pkill`.
A Linux machine beside a Windows one is the simplest setup. On Windows alone, run steps 16 to 20 inside
**WSL**, and install the tools below inside WSL too.

- **Bash**. Linux and macOS have it; on Windows it comes with WSL (`wsl --install`).

- The **.NET SDK 10.0.300 or later**, from <https://dotnet.microsoft.com/download>. Orkeon is a .NET
  tool, so the SDK comes first: `dotnet --version` must answer `10.0.3xx` or more.
- **Orkeon, with its CLI on your `PATH`.** It is published on nuget.org as `Orkeon.Scripting.Cli`:

  ```
  dotnet tool install --global Orkeon.Scripting.Cli
  ```

  `--global` installs into `~/.dotnet/tools`; put that folder on your `PATH` if the installer has not.
  Check with `orkeon --version`: this guide was written against **1.5.0**, the latest published
  version. `dotnet tool update --global Orkeon.Scripting.Cli` moves to a later one.
- **esbuild**, on the `PATH`: `npm install -g esbuild`, which needs Node.js. The crew is a TypeScript
  file, Orkeon compiles it with esbuild, and neither the .NET tool nor the host you build at step 17
  ships it. `orkeon doctor` tells you whether it is found.
- **Git**, on the `PATH` (`git --version`). Step 17 clones Orkeon's sources at a pinned commit and
  applies the campaign's patch; `rebuild.sh` stops with `git is missing` without it.
- A Microsoft 365 tenant with Teams. A **personal** Microsoft account will not work: the sign-in
  refuses it. If you have no tenant, the Microsoft 365 Developer Program gives one
  to those who qualify: check its conditions first.
- Administrator rights on that tenant. Every step marked "consent" needs them.
- A language model and its key. Any OpenAI-compatible endpoint will do: the two settings files hold the
  placeholders `<your-endpoint>` and `<your model>`, and read the key from the environment variable
  `ANTHROPIC_AUTH_TOKEN`. The campaign used `https://api.mammouth.ai/v1` with `deepseek-v4.1-flash`;
  another model may follow the crew's instructions differently. The model is also the running cost. The campaign measured **$0.002 to $0.038 per remote
  run**, depending on the length of the exchange ([04](04-test-report-and-limits.md), `T-2`). That is
  why the author runs a cheap one: `deepseek-v4.1-flash` through Mammouth costs a fraction of a cent
  per question, and a full test session stays under a dollar. Any other OpenAI-compatible provider
  works the same way — read its price per million tokens before you point the crew at it.
- **Python 3** on the `PATH`, as `python3`: it runs the calendar MCP server (step 24), prepares the
  memory database (step 25) and builds the app package (step 14).
- **`cloudflared`**, for the tunnel of step 17:
  <https://github.com/cloudflare/cloudflared/releases/latest>. The Linux binary is
  `cloudflared-linux-amd64`; the same page carries the macOS and Windows builds.
- The **.NET SDK of the first line** is also what builds the daemon at step 17: `orkeon-host` is not
  part of the `orkeon` CLI, and Orkeon's `global.json` asks for `10.0.300` with
  `rollForward: latestFeature`. Step 17 builds it once from Orkeon's sources, with the campaign's
  patch — that patch is what carries the sender's badge down to the crew, and therefore what makes
  the per-person memory of [03](03-crew-and-memory.md) work. About 4 minutes, once.
- The **PowerShell Teams module**, for step 15: `Connect-MicrosoftTeams` comes from it. It is a
  **Windows** module, with no Linux or macOS build, and it is installed once from an ordinary
  PowerShell window — no administrator rights needed:
  `Install-Module -Name MicrosoftTeams -Scope CurrentUser`.
- For Part B, a machine that can run the daemon continuously while the bot is in use.

---

## 1. Create the tenant, and cut off billing

Create the tenant at `https://www.microsoft.com/microsoft-365/business` — **Business Standard**
with its one-month free trial is enough. About ten minutes.

Then stop it from ever charging you: `https://admin.cloud.microsoft` → **Billing** → **Your
products** → on the trial line, the three dots → **Turn off recurring billing**. The trial stays
active until its expiry date and nothing is charged. Check that the subscription now reads
**Test subscription**.

The subscription page, once the recurring billing is off, reads like this: the **Test subscription**
panel, **Periodic Invoicing** carrying an expiry date instead of a renewal, and a **Unit price** of
**Free evaluation**.

![The **Test subscription** panel of the trial, with recurring billing off: an expiry date instead of a renewal, and a unit price of **Free evaluation**.](images/24-the-trial-subscription.webp)

The **Test subscription** panel of the trial, with recurring billing off: an expiry date instead of a renewal, and a unit price of **Free evaluation**.

## 2. Read the tenant id

Your tenant has a domain like `<something>.onmicrosoft.com`. Write it down.

Read the tenant id, a 36-character GUID, from the only authoritative place:

```
https://login.microsoftonline.com/<your-domain>.onmicrosoft.com/v2.0/.well-known/openid-configuration
```

Find `"tenant_id"` in the JSON and copy it.

The same id also reads straight off the portal, and that is the quickest way to check the JSON gave
you the right one — `https://entra.microsoft.com` → **Identity** → **Overview** → **Properties** tab
→ **Tenant ID**. The line carries the GUID with a copy button right beside it.

> **Steps 3 to 9 are optional.** They install the `chat_*` tools, which let your agents read
> and write in Teams under your name. The bot built below answers without them. See
> [02](02-agent-tools-chat.md).

## 10. Create the bot

`https://dev.teams.microsoft.com/tools/bots` → **+ New bot**.

- **Name**: `Orkeon Host`
- **Delivery method**: *HTTPS endpoint*. (`Socket mode` is out of scope here.)
- Change nothing else. **Create**.

Copy the **bot id** — a GUID. It is also the `id` of the app package you build in step 14.

This is the step that replaces the Azure Bot: a Teams-managed bot takes the place of the
"single-tenant application registration with a client secret, an Azure Bot using it" that the
Orkeon documentation describes. No Azure subscription, no credit card. The portal you land on is
this one — the whole bot fits on a single page:

![The bot's **Configure** page in the Teams developer portal: the delivery method, and the HTTPS endpoint address the bot listens on.](images/02-bot-teams-configure.webp)

The bot's **Configure** page in the Teams developer portal: the delivery method (*HTTPS endpoint*), and the endpoint address, shown here as a placeholder.

## 11. Create the client secret

On the bot's page: **Client secret** → **Add a secret** → **copy the value immediately**. It is
never shown again. Ours was 40 characters with no spaces.

## 12. Put the secret in the environment

The secret goes into an environment variable and nowhere else — never in a file, never in a chat,
never in a commit.

In the shell that will run the daemon:

```
export ORKEON_TEAMS_APP_SECRET='<the value you just copied>'
```

That sets it for the current shell only: set it again in every new shell, and again after a reboot.
Paste it **once** — two pastes glue two keys end to end.

Use whatever your own environment offers to keep a secret out of the shell history. The author's
container has a `workshop --secret ORKEON_TEAMS_APP_SECRET` command that prompts for the value and
sets the same variable; it belongs to that container, not to this guide, and nothing in the crew
depends on it.

## 13. Read the administrator's object id

`https://entra.microsoft.com` → **Identity** → **Users** → **All users** → click **your own**
account → copy the **Object ID** (a GUID).

This is the list of people allowed to talk to the bot. It is not a secret, but it is an
identifier, so keep it out of public documents. The daemon refuses to start on an empty list or on
anything that is not a GUID.

## 14. Write the app package

Three files, **at the root of a zip**: `manifest.json`, `color.png` (192 × 192) and `outline.png`
(32 × 32, white on transparent).

```json
{
  "$schema": "https://developer.microsoft.com/en-us/json-schemas/teams/v1.26/MicrosoftTeams.schema.json",
  "manifestVersion": "1.26",
  "version": "1.0.0",
  "id": "<bot id>",
  "developer": {
    "name": "<your name or company>",
    "websiteUrl": "https://example.org",
    "privacyUrl": "https://example.org",
    "termsOfUseUrl": "https://example.org"
  },
  "name": { "short": "Orkeon Host", "full": "Orkeon Host" },
  "description": { "short": "…", "full": "…" },
  "icons": { "color": "color.png", "outline": "outline.png" },
  "accentColor": "#16293B",
  "supportsChannelFeatures": "tier1",
  "bots": [
    {
      "botId": "<bot id>",
      "scopes": ["personal", "team", "groupChat"],
      "isNotificationOnly": false,
      "supportsFiles": true,
      "supportsCalling": false
    }
  ],
  "validDomains": []
}
```

Key by key: `$schema` is the schema the package validates against · `manifestVersion` the manifest
schema version, **1.25 or above** · `version` the app version, which must **increase** for every
update · `id` the Teams app id, equal to the bot id · `developer` your publisher contacts · `name`
the two display names · `description` the two descriptions · `icons` the two file names ·
`accentColor` the app's accent colour · `supportsChannelFeatures` set to `tier1` · `bots[0].botId`
the bot GUID · `bots[0].scopes` where the bot may be installed (personal chat, team, group chat) ·
`isNotificationOnly` whether it only pushes notifications · `supportsFiles` whether it handles
files · `supportsCalling` whether it handles calls · `validDomains` the domains the app may load,
empty for a bot with no tab.

There is **no `packageName`** key: we checked the 1.26 schema, and it is in no version of it. Write
the file in **pure ASCII**, without a BOM.

Two rules the schema enforces, and one it does not:

- The schema sets `additionalProperties: false` at the top level **and** on each bot. One unknown
  key anywhere is a refusal. This is how `packageName` fails, and how the developer portal's silent
  tolerance hides it until the server checks.
- `accentColor` is required, even though it looks decorative.
- The schema does **not** constrain `manifestVersion` — it accepts any string. The "1.25 or above"
  rule is the server's, and it shows up as *Update your manifest to include
  `supportsChannelFeatures=tier1`* when you use that field on an older version. Validate against the
  1.26 schema and stay on 1.26.

Validate before uploading against
`https://developer.microsoft.com/en-us/json-schemas/teams/v1.26/MicrosoftTeams.schema.json`.
`scripts/check-manifest.py`, run from the repository root, does exactly that on the manifest of step 14:
`python3 -I scripts/check-manifest.py docs/guides/teams/01-bot-in-teams.md <the schema>.json`. It names every key the
schema refuses or requires — a stray `packageName`, a missing `accentColor`, a `botId` that is not a
GUID, a malformed `version`, a second bot.

Zip the three files at the root — not inside a folder. The example does it for you: in its `teams-app/`,
copy `manifest.example.json` to `manifest.json`, fill it in, then run `bash zipper.sh`. It needs
Python 3 only, writes `orkeon-host.zip` beside the script and lists the three names it packed.

## 15. Publish the app to your organisation

Use PowerShell.

```
Connect-MicrosoftTeams
New-TeamsApp -DistributionMethod Organization -Path "<path>\orkeon-host.zip"
```

Sign in with the administrator account. `Connect-MicrosoftTeams` opens a browser and asks for your
password and a six-digit code: **chain password → code → button without pausing**, or the code
expires. Have your phone ready.

For a later version, bump `version` in the manifest, rezip, and:

```
Set-TeamsApp -Id <catalogue id> -Path "<path>\orkeon-host.zip"
Get-TeamsApp -DistributionMethod Organization
```

A successful `New-TeamsApp` gives a catalogue entry marked **Available to: Everyone** and
**Publishing status: Published**, immediately, with no approval step.

Write the `.ps1` in **pure ASCII**, or with a UTF-8 BOM.

## 16. Write the daemon settings

Lay out your workshop first: step 17 opens with the commands. The daemon reads `host/appsettings.json`.
Copy `host/appsettings.example.json` to that name and fill it in: `start.sh` refuses to start without it.

In the host's settings file, section `Orkeon:Host:Teams`:

| Key | Value |
|---|---|
| `Enabled` | `true` |
| `AppId` | the bot id |
| `TenantId` | the tenant id |
| `SecretEnvironmentVariable` | the variable **name**, never its value — `ORKEON_TEAMS_APP_SECRET` is the default |
| `AllowedUserIds` | `["<object id>"]` — empty, and the daemon refuses to start |
| `DefaultCrew` | the name of your crew |
| `Routes` | a **list**, not an object, because a Teams channel id contains `:` |
| `Routes:<i>:Channel` | the channel id, `19:…@thread.tacv2`, **without** a thread's `;messageid=…` |
| `Routes:<i>:Crew` | the crew to run for that channel |
| `Prefix` | `http://localhost:3978/` |
| `ProgressInterval` | `00:02:00` |

The same file carries the model the daemon thinks with, in its `Llm` section: `BaseUrl`, `Model`, and
`ApiKeyEnvVar` — which names the environment variable holding the key, exactly as
`SecretEnvironmentVariable` names the bot's. The example ships
`"ApiKeyEnvVar": "ANTHROPIC_AUTH_TOKEN"`, and that variable has to be set in the shell that runs the
daemon, the way step 12 sets the bot's secret:

```
export ANTHROPIC_AUTH_TOKEN='<your model key>'
```

Without it the daemon starts, the tunnel comes up, and the crew answers nothing: every model call is
refused for want of a key. `BaseUrl` and `Model` are placeholders in the example —
replace them with yours: any OpenAI-compatible endpoint will do, as
[Before you start](#before-you-start) says.

**The crew and its folders.** `Orkeon:Host:Crews` is a list; each entry declares one crew:

| Key | Value |
|---|---|
| `Name` | the name `DefaultCrew` and `Routes:<i>:Crew` use |
| `Path` | the crew's **definition**: a **folder** for a YAML crew, the **`.ork.ts` file** for a TypeScript crew, never the folder that contains it |
| `Mounts` | the folders this crew may reach, one `<real folder>:<virtual path>:<rights>` per line, `ro` or `rw` |

The host does not read `mounts.json`: what `Mounts` leaves out, the crew does not see. The example lists
four, and you replace `<absolute path>/teams/assistant-teams-v2` with your crew's folder:

```json
"Mounts": [
  "<absolute path>/teams/assistant-teams-v2/sales:/sales:ro",
  "<absolute path>/teams/assistant-teams-v2/hr:/hr:ro",
  "<absolute path>/teams/assistant-teams-v2/deliverables:/deliverables:rw",
  "<absolute path>/teams/assistant-teams-v2/journal:/journal:rw"
]
```

- Write **absolute paths**: a relative one depends on the folder the daemon is started from. Each folder
  must exist, or the daemon refuses to start and names the crew and the folder.
- **Do not add `/inbox` or `/outbox`.** With `Orkeon:Host:Files:Enabled` set to `true`, as in the
  example, the host gives each conversation its own two folders: `/inbox`, read-only, for what the person
  sends, and `/outbox` for what the crew hands back. A mount on either name is refused at start. The
  crew's own `inbox/` folder serves `run.sh` only.
- `/sales` and `/hr` are read-only: the crew reads your files and cannot change them.

**The web addresses the crew may read.** `Security:Url`, at the top level of the same file, bounds the
tools that open an address, `web_scrape` and `http_api`:

| Key | What it does |
|---|---|
| `AllowedDomains` | the only domains, with their subdomains, the crew may open. The example allows `orkeon.org` alone: add yours. An **empty list allows every public domain** |
| `BlockPrivateIPs` | `true` refuses private and loopback addresses, so a message cannot make the crew read your internal network |
| `ResolveDNS` | `true` resolves the name first and applies the same refusal to the address behind it |

**Files in Teams need one key, and soon two.** `SharePointNames` holds your tenant's SharePoint name —
`contoso` for `contoso.sharepoint.com`. Leave it empty and no file passes.

`CertificatePathEnvironmentVariable` names the environment variable that holds the path of a PEM
certificate. **Until 2027-03-01 you can leave it unset**, as the campaign did: files pass through
temporary addresses, and the daemon warns about it at start-up. **From that date Microsoft ends those
addresses**, and every SharePoint file is refused without two things: the certificate, and the permission
`File.ReadWriteSelected.User` in the app's manifest, which Teams accepts from 2027-01-15. Orkeon's
[service host](https://github.com/Orkeon/orkeon/blob/main/docs/architecture/service-host.md#files-in-teams)
page gives both. The campaign tested neither.

One key you can leave out: `ServiceHosts` adds Bot Connector hosts replies may go to, beside the ones
Microsoft publishes; an activity naming any other host is refused whatever its token says.

`ProgressInterval` throttles the progress messages only — not the acknowledgement, not the final
answer — and flushes the last suppressed line at the end. Its default is 5 seconds. A run shorter
than the interval still emits all the progress messages.

## 17. Start the daemon and the tunnel

From here on, every command is written from the root of **your workshop** — the folder that holds
`teams/` and `settings/` — and `<your workshop>` below stands for its absolute path. Put the
crew, the host and the settings file where that root expects them, as [README](README.md#your-workshop)
says. `<slug>` is the name you choose for the crew's folder, and `<this repository>` is your clone:

```
mkdir -p <your workshop>/teams <your workshop>/settings/<slug>
cp -r <this repository>/examples/01-teams/01-teams-bot <your workshop>/teams/<slug>
cp -r <this repository>/examples/01-teams/01-teams-bot/host <your workshop>/host
cp <your workshop>/teams/<slug>/settings.example.json <your workshop>/settings/<slug>/appsettings.json
```

The scripts and the patch come with `host/`. There are two settings files:
`settings/<slug>/appsettings.json` serves `run.sh`, `host/appsettings.json` serves the daemon. The author's own workshop, which also
holds the crew's history, is at <https://github.com/Orkeon/orkeon-workshop>.

**Two files must be ready before the bot answers anything.** The first is `host/mcp/calendar-config.json`:
without it the MCP server exits at once and the crew is refused **at start, before any model call** —
the message is quoted in [03](03-crew-and-memory.md), step 24. The second is the memory database:
without it the crew still starts and answers, but nothing a person says is remembered. Both are one
command, and both are explained where they belong:

```
cp <your workshop>/host/mcp/calendar-config.example.json <your workshop>/host/mcp/calendar-config.json
bash <your workshop>/teams/<slug>/prepare-memory-store.sh
```

Fill the copy in afterwards — tenant, application, the people allowed ([03](03-crew-and-memory.md),
step 24) — and paste the path the script prints into
`<your workshop>/teams/<slug>/crew/tools/memory/domain.ts` ([03](03-crew-and-memory.md), step 25).

**First, build the daemon.** `orkeon-host` is not part of the `orkeon` CLI: build it once, about
4 minutes:

```
bash <your workshop>/host/rebuild.sh
```

The script pins Orkeon commit `30be071a`, applies `host/PATCH-campaign-teams-01.patch`, and leaves
the binary at `host/bin-patched/orkeon-host`, which is what `start.sh` runs. The patch is what
carries the sender's badge down to the crew ([03](03-crew-and-memory.md), step 25). Without it the
bot still answers — the crew's guard-rails fall back to answering with no memory — but the
per-person memory is gone. As of 2026-12-16 no published release carries the fix: v1.5.0 is
the last one, and `main`'s `ChatGateway.cs` is identical to v1.5.0's.

**The build checks itself, and it was measured.** `rebuild.sh` ends by running `--version` on what it
produced, and stops with `no binary was produced` if there is none. On the machine this guide was
written from, that line reads `orkeon-host 1.5.0+30be071a8a32eb22ff706f7d1eadad3202230cdf`, and the
patched method is in the built assembly: `strings host/bin-patched/orkeon-host.dll | grep -c WithSender`
returns `1`. The same two commands check your own build. What they do **not** establish is that the
patch belongs to Orkeon: it is a demonstration patch written for this campaign, not a contribution.
Nor do they establish that the badge really arrives — that takes a run, not a build: see
[03](03-crew-and-memory.md), step 25, *What is measured, and what is not*.

Then the daemon and the tunnel. It listens in clear on `http://localhost:3978/` and answers
`POST /api/messages`.
Microsoft calls over HTTPS only, so a relay has to terminate TLS in front of it. The route that
worked is `cloudflared`'s quick tunnel — free, no account:

```
cloudflared tunnel --url http://localhost:3978 --http-host-header localhost:3978 --no-autoupdate
```

In this workshop one script does both and prints the address:

```
bash <your workshop>/host/start.sh
```

`Ctrl-C` stops both. **Leave the window open**: close it and the bot dies.

The address the tunnel hands you is the one to copy into the portal, and it changes at every start.
The check that matters: a `POST` without a token to `<address>/api/messages` must answer **401** — a
refusal, and therefore a live endpoint. Silence or a connection error means the tunnel is not
reaching the daemon.

![The `trycloudflare.com` address the tunnel handed back, the check that it is the one registered in the portal, and the 401 answer proving the endpoint is alive.](images/14-live-tunnel.webp)

The `trycloudflare.com` address the tunnel handed back, the check that it is the one registered in the portal, and the 401 answer proving the endpoint is alive.

The `--http-host-header localhost:3978` is not optional: the daemon listens on `[::1]` and answers
only to the name `localhost`, so a `curl` to `127.0.0.1:3978` fails too. Orkeon's documentation
offers `Prefix: http://+:3978/` to listen everywhere; keeping `localhost` is narrower and
therefore better.

To stop the tunnel, use `pkill -x cloudflared` — never `pkill -f`, which matches the calling
shell's own command line and kills your shell.

![The daemon's terminal in a failing case: a POST with no token answers 530, the tunnel is not reaching the daemon.](images/19-the-host-log.webp)

The daemon's terminal in a failing case: a `POST` with no token answers `530` instead of `401`, so the tunnel is not reaching the daemon. The two last lines are the reminder to paste the new address into the portal.

## 18. Register the messaging endpoint

The tunnel prints an address like `https://<words>.trycloudflare.com/api/messages`.

`https://dev.teams.microsoft.com/tools/bots` → **Orkeon Host** → **Configure** → field
**Endpoint address** → paste → **Save**. The Save button stays inactive until there is something
to save.

Check it is alive — a live endpoint answers **401** without a token, which is a refusal and
therefore a good sign:

```
curl -i -X POST -H 'Content-Type: application/json' -d '{}' https://<address>/api/messages
```

Redo this at every restart, and never set the address before the tunnel is running.

## 19. Install the app in a channel

1. Open `https://teams.cloud.microsoft`. Not `teams.microsoft.com`, which opens the desktop app.
2. Open the channel you want.
3. In the message box, type **`@`**.
4. In the list that opens, click **Add an agent to the channel**.
5. Search **Orkeon Host** and add it.
6. Type **`@Ork`** again: **Orkeon Host** must now appear in the list.

Step 4 is easy to miss: **Add an agent to the channel** sits towards the bottom of the `@` list, under
the people.

![The @ list in the message box, with *Add an agent to the channel* under the people.](images/05-add-the-bot-to-the-channel.webp)

The @ list in the message box, with *Add an agent to the channel* under the people.

If Teams shows a red *You need to sign in again* banner, or the app list comes up empty, see
[The workaround written as the cause](04-test-report-and-limits.md#the-workaround-written-as-the-cause).

## 20. Talk to it, and check

Search for `Orkeon Host` and **Open** it, then type `hello`. That is a direct conversation, and **no
`@` is needed there**: everything you type reaches the bot. The `@` is a rule of channels, not a
rule of the bot.

![The bot's greeting in the private conversation: the files it can read, and what it does with them.](images/15-what-the-bot-can-do.webp)

The bot's greeting in the private conversation: the files it can read, and what it does with them.

Then the real test, in the channel: type `@`, click **Orkeon Host** so the name becomes a pill, a
space, then your message:

```
@Orkeon Host hello
```

![The `@` list in a channel: pick **Orkeon Host** so the name becomes a pill.](images/16-addressing-the-bot.webp)

The `@` list in a channel: pick **Orkeon Host** so the name becomes a pill.

In a channel, Teams delivers only messages that mention the bot: without the `@`, no run starts.
The answer may not be visible in the channel — it is inside a **thread** under your message, so
click **N replies**.

Success is one reply in the thread, and one `CrewRunner … started` line in the daemon's log. The
answer looks like this — a real one, from the campaign:

![The crew's answer in the channel thread: a table of what the five customers owe.](images/04-answer-in-the-channel.webp)

The crew's answer in the channel thread: what the five customers owe, 30 750 € in total.

The figures come from `/sales/customers.csv`, which ships with the example: ask the same question and
you must get the same table.

**Then send the bot a file.** Teams passes files in the private conversation only, never in a channel.
Open that conversation, attach the example's `sales/sales-december-2026.csv` to a message, type
`analyse the file I have just sent` and send. The file lands in the conversation's `/inbox`. December 2026
holds 22 orders for 87 150 € excl. tax, and the file carries its own expected answer in its trailing `#`
comments.

---

# Putting the tenant back

Do all three when you are finished.

> **If you took the short path** — steps 3 to 9 skipped, so part A never happened — each of the three
> undoes one step, and only the ones you actually did apply: step 6 for the first, step 9 for the
> second, step 1 for the third.

1. **Re-enable security defaults** — `https://entra.microsoft.com` → **Identity** → **Overview** →
   **Properties** → bottom → **Manage security defaults** → **Enabled** → **Save**. The green
   *Your organization is protected by security defaults* tick must come back.
2. **Close the transcript switches** — `https://admin.teams.microsoft.com` → **Meetings** →
   **Meeting settings** → **Transcript API access** → **Microsoft Graph access** → **Off**, and
   **Configure** → **Include speaker attribution** → **Off** → **Apply** → **Save**.
3. **Cut off billing**, if you have not already (step 1).

The first one is done when the bottom of the **Properties** tab reads *Your organization is
protected by security defaults* again, with its green tick and its **Manage security defaults** link.

---

**Next:** [02 — the `chat_*` tools](02-agent-tools-chat.md)
**Back to:** [00-start-here](00-start-here.md)
