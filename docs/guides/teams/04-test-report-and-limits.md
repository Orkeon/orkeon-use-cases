# What was measured, and what is missing

For a reader who wants the figures before the clicks. Nothing here is a brochure: every line carries
its test identifier, listed in [07](07-controls.md). The logs behind the figures are not published.
This document stands on its own — you do not need to have followed 01 to 03.


# What the bot can do

This guide installs a bot; here is what it does once installed. The list is not from a brochure: it comes
from the campaign's tests, each with its identifier.

Two words on how to read those identifiers:

- a line marked *(read)* is established by **reading Orkeon's code**, not by playing it against a tenant;
- a line without that mark was **played** against a real Microsoft 365 tenant, in November and
  December 2026.

## A total that is easy to misquote

The test plan first held **90** controls. The **six** of family `G`, the calendar, were added on
**2026-12-10**, which makes **96** (9 + 29 + 19 + 3 + 5 + 8 + 7 + 6 + 4 + 6). Of those 96:

| State | Count | What it means |
|---|---|---|
| `done` | 94 | the answer is established — not necessarily "it works" |
| `not testable` | 2 | out of reach in this container, the reason is written down |

"`done`" does not mean "passed": a test is `done` also when its verdict is a **gap** between the
documentation and the binary, or a **defect** nobody had written down. That is why the section "what it
cannot do" is as long as the other one, and why it belongs in this document.

## The 96 controls, counted

`done` means "the answer is established". It is not a verdict. Every one of the
96 lines has now been read one by one and given a **normalised** verdict, and the count below is
**computed from that classification**, never added up by hand. The full table is
[07 — the controls](07-controls.md).

| Verdict | Count | What it means |
|---|---|---|
| **`OK`** | 73 | as documented: what the documentation announces, the binary does |
| **`gap`** | 9 | the documentation and the binary disagree — written down, not hidden |
| **`defect`** | 3 | the behaviour is wrong even though the documentation says nothing |
| **`in part`** | 4 | one half of the line is established, the other is not |
| **`not testable`** | 2 | the test needs something this tenant does not allow; the reason is written down |
| **`already there`** | 3 | Orkeon already does it — checked by reading, not by playing |
| **`a tool to write`** | 1 | tool not built yet: Teams allows the operation, no Orkeon tool reaches it |
| **`—`** | 1 | not a test at all: a rule to keep in mind |
| | **96** | |

**How each line was established** matters as much as the verdict, and the two are counted separately:

| | Count |
|---|---|
| **run** against the real tenant | 64 |
| **run offline**: run for real, without reaching the tenant | 5 |
| **read** in the code or the documentation — never played | 23 |
| **partly**: one half run, the other read | 2 |
| **—**: not a test | 2 |

The register separates two ways of running a line. **`run`** was played against the real tenant.
**`run offline`** was executed for real — a start of the host, a script, a local call — without reaching
the tenant: it proves what the binary does, not what Microsoft answers.

A `gap` is not a failure — it is a line the documentation will have to pick up. A `defect` is not an
accident — it is a design choice, written down to be argued with. And none of this is a success rate:
**63 of the 96 lines come from a plan written before the tests.**

## The ten families

| Family | What it covers | Tests |
|---|---|---|
| **P** | the Microsoft prerequisites nobody gets around: tenant, licences, consent, security defaults | 9 |
| **A** | Part A — the eleven `chat_*` tools: Orkeon calls Microsoft under your name | 29 |
| **B** | Part B — the `orkeon-host` bot: Microsoft calls Orkeon under its own name | 19 |
| **C** | the crossing of the two: an agent reads while the bot replies | 3 |
| **S** | compartmentalisation: allowed places, private channels, a second account | 5 |
| **M** | what Microsoft does without Orkeon: roles, retention, audit, guests, SharePoint, Entra ID | 8 |
| **E** | emission: what Teams allows and Orkeon does not do | 7 |
| **X** | the blind spots: injection, outage, lost permission, the date | 6 |
| **T** | cross-cutting: Studio, cost, journal, directory | 4 |
| **G** | the calendar: reading named people's calendars, booking meetings | 6 |
| | | **96** |

On top of that sits a **24-scenario end-to-end bench**, played on 2026-12-09 and 2026-12-10: 51 runs of which 50
went through, then 40 of which 39. "Went through" means the run finished, not that the answer was right —
the per-scenario verdicts were overwritten by a late attempt and can no longer be read. Only the
aggregates remain.

## What it can do

**Converse.** It answers a question asked in a private conversation and a mention in a service's channel;
it drops its reply into the thread under the message rather than into the channel's body; it reports
progress ("Working on it…"); it stops a running mission on `/stop` (`B-8`) and says where it stands on
`/status`, without consuming a mission; it ignores a message that does not mention it; it renders pasted
HTML as plain text without executing it. The small crew these channel tests used answered in
French or English, after the question (`BOT-12`); the crew you install always answers in English.

**Publish and write.** Publish a summary in a channel under your name (`chat_send`, `A-3`), know which
services it may read and write (`chat_list`), read back a channel's latest messages (`chat_read`, `C-2`),
know who is in a channel (`chat_members`), edit then delete a published message (`chat_edit`,
`chat_delete` — the full cycle played on a channel, `E-4`), react to a message (`chat_react`, `E-3`), and
render Markdown as HTML, tables included (`A-3`).

**Cross the two faces.** Coexist with the bot in the same channel without interference — the channel
carried three writes, two identities, no collision (`C-1`) —, read what the bot wrote (`C-2`), and sign
distinctly: the crew under your name, the bot under its own (`C-3`).

**Compartmentalise.** Bound a team's readable and publishable places (`AllowedPlaces`, `S-1`), refuse a
place outside the perimeter by name, cap a team's sends (`Send:MaxPerHour`), read a private channel the
bot was never added to (`S-2`), not see the private conversations it was not invited to, and apply the
directory's rights according to the sender's badge (`S-5`).

**Handle files.** Receive a file handed over by a person, receive an image, attach a file to a message
published in private (the copy goes through `/outbox`, `A-1`), and read back a meeting transcript with who
spoke (`A-5`) — provided the tenant allows it, which by default it does not (`P-9`).

**Keep the calendar.** Read named people's calendars, free slots and working hours (`G-1`); create a meeting
and make Microsoft send the invitation (`G-2`); wait for an explicit yes before creating (`G-3`); refuse a
person off the list without inventing a calendar (`G-4`); book the meeting in the requester's own calendar
(`G-5`), and do the same for any authorised account (`G-6`).

**Remember.** Each person has their own note, their own history and their own RAG collection, named by
their badge — two people talking to the same bot never cross. The detail is at
[step 25](03-crew-and-memory.md#25-the-memory-person-by-person).

**Guard itself.** Refuse at startup a crew that declares a tool without the right, or a misspelled
setting, naming the key (`B-1`); refuse an account off the list before any routing; compartmentalise its
own data; measure and cap the cost of a run (`T-2`, measured at **$0.002 to $0.038** per remote run
depending on length); filter injection attempts (`X-1`, read).

## What it cannot do

This list counts as much as the previous one. It is made of what the campaign measured, not of what it
assumes.

| What is missing | Test | What you get |
|---|---|---|
| Post the bot's reply when it has lost the right to write | `B-4`, `X-3` | the error is **swallowed**: `Warning` in the journal, run not marked failed, nobody sees anything |
| Protect the input | `X-2` | a **76 000-character** message goes through whole, without a word: the 20 000 cut only protects the output |
| Mask secrets in the journal | `T-3` | tool arguments are written **verbatim**, truncated at 120 characters per value |
| Know the date | `X-5` | the date is injected nowhere: "tomorrow" has no referent. Only the calendar tools resolve `today`, `tomorrow` and `the day after tomorrow`; they refuse any other word for a day |
| Resume an interrupted run | `X-4`, `B-5` | the run survives as a record (`orphaned`, `failed`), nothing picks it up |
| Deliver an activity exactly once | `B-3` | a guard exists (15 min, 4 096 entries), two doors stay open |
| Deliver everything it announces | `A-2` | `chat_search` announces ten results and hands over two |
| Name a place refusal | off-plan | a place of an unauthorised category has no named refusal |
| Speak Spanish | off-plan | Spanish gets an answer in English — so does every language with the crew you install |
| Prevent a file from leaving | off-plan | an agent copies into `/outbox` a file from a folder mounted read-only |
| Serve as a directory | `S-4`, `M-6` | Teams roles and Entra groups unusable: bare GUIDs, no identity tool |
| Reach SharePoint behind a channel | `M-5` | the `drive_*` tools target `/me/drive` hard-coded |
| Put up buttons | `E-5` | no button card in Teams: `/stop` is the whole message |
| Create a channel or a team | `E-7` | none of the eleven tools does it — Teams allows it, Orkeon does not expose it |

Two tests are `not testable` and say so: `M-3` (a channel shared between two organisations needs a second
licensed tenant) and `T-1` (Orkeon Studio's code is not in the container). `E-1` and `E-2` are not in
this table because nothing is missing from them: [07](07-controls.md) marks mention and reply-to
**`already there`** — `chat_send` accepts `mentions` and a `reply_to`, and the `TeamsWebhook` mode
refusing both is the sign that the others carry them. They were read in the code and never played
against the tenant: what is open is a test, not a capability.

## What it could do in a business

None of what follows is built or tested. It is what the capabilities measured above make plausible, and
every line says what it rests on — read it as a list of work, not a shopping list.

**One front door for internal questions.** This is already what this guide's crew does: a person asks in
private, the answer comes back, and the per-badge memory means the second question picks up from the
first. Point the company's documents at a RAG collection and let the assistant search it. *Rests on:* the
`chat_*` tools, the per-badge memory.

**The assistant that books the meetings.** "Find a slot with so-and-so next week and book it" is measured
end to end (`G-1` to `G-6`), including the refusal of a person off the list and the explicit yes before
creating. *Rests on:* family `G`, the `calendar` MCP server.

**The meeting minutes.** A run can read a transcript with its speakers (`A-5`) and publish a summary in
the service's channel (`chat_send`). What is missing is administrative, not technical: access to
transcripts is closed by default at Microsoft (`P-9`). *Rests on:* `A-5`, `A-3`.

**Broadcasting an instruction.** Publish in several channels at once, under your name, mentioning the
people concerned (`E-1`), while staying bounded by `AllowedPlaces` and `Send:MaxPerHour`: an announcement
cannot go out in a channel you have not authorised. *Rests on:* `S-1`, `E-1`, `E-2`.

**Watching a file.** An agent can read back a channel's latest messages (`chat_read`) and attach a
document to its reply (`A-1`). A scheduled crew would produce a daily briefing. *Rests on:* `chat_read`,
`chat_attach`.

**One assistant per service, compartmentalised.** Two crews, two services, the same question: each sees
only its own perimeter (`S-5`), and a private channel stays readable by the application even without the
bot (`S-2`) — so a service can keep its private channel and still be served. *Rests on:* `S-1`, `S-2`,
`S-5`.

**What you would have to build first.** A directory, because no identity tool exists (`S-4`, `M-6`) and
the badge is a bare GUID today; resuming an interrupted run (`X-4`); and the date in the prompt (`X-5`),
without which "tomorrow" means nothing outside the calendar tools.

---

# The problems we hit

The procedure above is what we would do again. This is what we did first.

## The Azure Bot that asks for a subscription

We started where the Orkeon documentation pointed: an **Azure Bot** resource, created from the Azure
portal, which is what the classic Teams bot setup looks like. The **Create an Azure Bot** blade asks
for a **Subscription** and a **Resource group** before it will go any further, and it refused — an
Azure Bot needs a subscription, and a subscription needs a payment method.

This is not a bug and there is no way around it in the free tier: the Azure Bot path costs money
before it does anything. **Cost: an evening.** The Teams-managed bot in step 10 does the same job
with no subscription at all, and the rest of this guide is built on it.

## The digit read off a screenshot

We took the tenant id from a screenshot of the Entra page. At screen resolution a `6` and an `8`
look alike, and ours was wrong by one character. The first sign-in failed with `AADSTS90002`,
which points at your configuration rather than at the digit, so we went looking in the wrong
place. **Cost: one hour.** Read the id from the OpenID configuration page, where you can copy it.

## Security defaults: what you are trading

Step 6 is the least comfortable step in this guide, and we did not understand it at first.

The sign-in failed with `AADSTS530035` — *your sign-in was successful but you don't have
permission to access this resource*. We concluded that the device-code flow was blocked on new
tenants and wrote that conclusion into our notes, with a workaround: use the browser instead.

The conclusion was false. `AADSTS530035` blocks **both** flows — the device code and the loopback
redirect — because security defaults refuse any application registered as a public client. There
is no fallback, only the fix in step 6. The false conclusion stayed in the notes, was re-read the
next morning, cited, and followed. **Cost: one extra day**, on top of the evening already spent.

What step 6 actually gives up: mandatory MFA, the blocking of legacy authentication, and the
protection of privileged actions. On a dedicated trial tenant that is a fair trade. On a
production tenant it is not, and the middle ground — a conditional access policy — requires Entra
ID P1, which Business Standard does not include. This is why
[Putting the tenant back](01-bot-in-teams.md#putting-the-tenant-back) is part of the recipe and not an afterthought.

## The Publish button that never finished

We published the app package from the Teams developer portal, as the interface invites you to. The
entry sat at *Published version: --*, *Status: Blocked*, with `Publish` greyed out reading "Action
in progress". Indefinitely. A Microsoft app-management migration was in flight on the tenant, and
the portal was creating a submission the admin centre could not approve.

We waited, because the interface said something was in progress. **Cost: half a day.** The
PowerShell route in step 15 published the same package in a minute.

## The script that announced a success Microsoft had refused

Our first publishing script printed *Application published*. Microsoft had refused. The script
wrote to the cloud and never read the answer.

We then spent time debugging a *publication* failure when the app was **not in the organisation
catalogue at all** — we were debugging a step that had never run. Check that the thing exists
before debugging why it is broken.

## The workaround written as the cause

Teams showed a red *You need to sign in again* banner and an empty app list. We found that a
dedicated browser profile fixed it, and wrote that down as the cause.

The profile was not the cause. It worked because it held **no other Microsoft account**. The real
cause is the other accounts signed in in the same profile: sign them out and the banner goes. We
had written a workaround into the procedure as a verified fact, which is the same mistake as the
device-code conclusion, in a smaller key.

Two things follow. The **desktop Teams app has its own credential store**, so the browser fix
changes nothing there — the gesture has to be done twice. And a **private window is not a fix**:
it only means a fresh session and the password again.

## A channel has two names

Designating a channel by its display name is refused: *No match for channel 'General': use the id
chat_list returns*. Worse, Teams displays the channel's name in French where the API returns `General` — two
spellings of one channel, and **neither works as a place**. Only the identifier does.

## Smaller things, each one an hour or less

| What | What it looked like | The cause |
|---|---|---|
| `packageName` in the manifest | `SchemaError_AdditionalProperties` | no schema version has that key; the portal accepts it silently |
| Manifest below 1.25 | *Update your manifest to include `supportsChannelFeatures=tier1`* | the field does not exist in older schemas |
| `teams.microsoft.com` | opened the desktop app | the web client is `teams.cloud.microsoft` |
| App installed but not mentionable | added from the Store, bot absent from the list | *Add an agent to the channel* is the gesture |
| `AADSTS70008` | the sign-in code expired | chain password → code → button without pausing |
| `.ps1` parse error | `The terminator " is missing in the string.` | a BOM-less `.ps1` is read as Windows-1252; write pure ASCII |
| `405` on `/api/messages` | seen in a browser | only `POST` is accepted; a live endpoint answers `401` |
| Bot silent after a restart | nothing in Teams | the quick tunnel changes address; re-register the endpoint |
| `pkill -f` | our own shell died | the pattern matches the calling command line; use `pkill -x` |
| Tunnel cannot reach the daemon | connection refused | the daemon answers only to `localhost` |
| Account disconnected | `NOT READY: … needs a sign-in` | `Rights` or `AdminGranted` was edited; re-run `orkeon chat login teams` |
| Compaction failures | `compaction failed (n in a row)` | `ContextWindowTokens` was set below the crew's fixed prompt |
| A ghost catalogue entry | a duplicate marked *Blocked* | a leftover from an earlier trial; unified app management greys out the delete commands |
| `replies: 4` for one expected answer | a thread that looks busier than it is | the counter includes the bot's progress messages |
| The answer not in the channel | nothing appears under your message | it is inside the thread; click **N replies** |

---

# What is still open

- **Files in Teams** work today without a certificate, in both directions — a file you send, `/get`,
  `chat_attach` — and the campaign measured them that way. They go through temporary addresses that
  Microsoft ends on **2027-03-01**. From that date the host needs a certificate, because SharePoint
  refuses a client secret, and the app's manifest needs the permission `File.ReadWriteSelected.User`,
  which Teams accepts from 2027-01-15. That second setup is what is still open: nobody has played it.
- **Tenant audit is off by default** on Business licences, and turning it on is not retroactive.
- **Shared channels** accept neither a personal account nor a guest; they go through B2B direct
  connect.
- **National clouds**: `Cloud` accepts `Global`, `UsGov` and `UsGovDoD`. `China` is refused. The
  Teams *host* channel is a different matter — our campaign did not test it outside `Global`.
- **Compaction** is where the campaign's open questions are: the summary cap is untested; on
  the first run, 2026-11-30, compaction failed and repeated, and the count taken on the campaign's last day of testing,
  2026-12-11, found the crew compacting successfully twice out of twenty-three attempts. The floor
  is a constant in `tokensBefore` and `tokensAfter`, which makes the headline percentage understate
  what actually happens to the conversation.

---

**Next:** [05 — possible uses](05-possible-uses.md)
**Back to:** [00 — start here](00-start-here.md)
