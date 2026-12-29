# The 96 controls, one by one

This chapter lists what the campaign checked in November and December 2026, and what it found. The logs
and the screenshots behind each line are **not published**: a verdict here is the campaign's own report,
and the way to check it is to repeat the control on your tenant.

The counts below are recomputed from the rows by `scripts/build-table.py`. The verdicts are a human
reading: the script counts them, it does not decide them.

## How to read the table

| Verdict | What it means |
|---|---|
| **`OK`** | the binary does what the documentation announces |
| **`gap`** | the documentation and the binary disagree |
| **`defect`** | the behaviour is wrong, even though the documentation says nothing |
| **`in part`** | one half of the line is established, the other is not |
| **`not testable`** | the test needs something the campaign did not have |
| **`already there`** | Orkeon already does it |
| **`a tool to write`** | Teams allows it, no Orkeon tool reaches it yet |
| **`—`** | the line is not a test |

| How it is established | What it means |
|---|---|
| **`run`** | played against the real Microsoft 365 tenant |
| **`run offline`** | played on the machine, without reaching the tenant |
| **`read`** | established by reading Orkeon's code or the documentation: **it was not played** |
| **`partly`** | one half played, the other read |
| **`—`** | the line is not a test, or could not be played |

The identifiers come from three lists, and the prefix says which: `PLAN` is the test plan, `FICHE` the
sheet of the `chat_*` tools, `BOT` the tests of the bot. Always quote an identifier with its prefix:
`PLAN-B-01` and `FICHE-B-01` are two different controls. Elsewhere in this guide, an identifier without
a prefix, such as `B-4`, is a line of the test plan.

## The count

| List | Lines | Counted |
|---|---|---|
| the test plan, `PLAN` | 63 | **63** |
| the agents' chat tools, `FICHE` | 22 | **22** |
| the bot, `BOT` | 12 | **11** |
| **total** | **97** | **96** |

The counted total is **96**. `BOT-12` is listed and not counted: it observes the language of an answer,
which is not something that passes or fails.

### By family

The 22 lines of the `chat_*` tools are family `A`, and the bot's 11 lines are family `B`.

| Letter | Family | Counted |
|---|---|---|
| **P** | Microsoft prerequisites | 9 |
| **A** | part A — the eleven `chat_*` tools | 29 |
| **B** | part B — the `orkeon-host` bot | 19 |
| **C** | the two fronts crossing | 3 |
| **S** | compartmentalisation | 5 |
| **M** | what Microsoft does without Orkeon | 8 |
| **E** | emission — what Teams allows and Orkeon does not do | 7 |
| **X** | blind spots | 6 |
| **T** | cross-cutting | 4 |
| **G** | the calendar | 6 |
| | **the ten families** | **96** |

### By verdict, and by what establishes it

| Verdict | Counted |
|---|---|
| **`OK`** | 73 |
| **`gap`** | 9 |
| **`defect`** | 3 |
| **`in part`** | 4 |
| **`not testable`** | 2 |
| **`already there`** | 3 |
| **`a tool to write`** | 1 |
| **`—`** | 1 |

| How it is established | Counted |
|---|---|
| **`run`** | 64 |
| **`run offline`** | 5 |
| **`read`** | 23 |
| **`partly`** | 2 |
| **`—`** | 2 |

## The controls

### 1. The test plan (`PLAN`)

#### P — Microsoft prerequisites

| Id | Control | Expected | How it is established | Verdict | Result |
|---|---|---|---|---|---|
| `PLAN-P-01` | The **security defaults** block every connection | `AADSTS530035` — on the **device code AND on the loopback**, with no fallback | run | **OK** | the security defaults block every connection, confirmed on screen |
| `PLAN-P-02` | **Admin consent**: which rights, and the refusal without it | without consent, the connection fails with a message that names the missing right | read | **OK** | eleven delegated permissions, listed one by one; the real refusal was not run |
| `PLAN-P-03` | The **25 licences**: how many are free | the tenant gives 25 of them; to be read before building the set-up | run | **OK** | 25 licences bought, 2 assigned, 23 free — read from the screen |
| `PLAN-P-04` | What a Teams **account without a licence** sees | an account without a licence does not appear in a team; to be checked | run | **in part** | a guest without a licence does appear in a team; a member without one was not tried |
| `PLAN-P-05` | An **administrator can block the application** | the admin centre can forbid the app, or restrict who installs it | partly | **in part** | the capability exists in the tenant catalogue; the blocking gesture could not be run |
| `PLAN-P-06` | The **owner's object id**, read and not guessed | a stable identifier, written down | run | **OK** | the object id is read at the source, and written into the campaign's directory |
| `PLAN-P-07` | The **tenant, app and bot identifiers**, read | three identifiers, each written in with its account type | run | **OK** | the tenant, app and bot identifiers are read, never guessed |
| `PLAN-P-08` | The **security defaults put back** at the end of the campaign | a gesture to make **before** closing, and to write down | run | **OK** | security defaults restored on 2026-12-07, Entra confirmation on screen |
| `PLAN-P-09` | **API access to meeting transcripts** | open, or closed by default? | run | **OK** | API access to transcripts is closed by default, and reopens in the Teams admin centre |

#### A — part A — the eleven `chat_*` tools

| Id | Control | Expected | How it is established | Verdict | Result |
|---|---|---|---|---|---|
| `PLAN-A-01` | `chat_attach` — attaching a file to a message | the file arrives as an attachment, readable | run | **OK** | three attachments in a single run: the produced file goes out, the read-only file is refused, the copy in /outbox goes out |
| `PLAN-A-02` | `chat_search` — the **real scope** | what it finds, in which places, and what it does **not** find | run | **gap** | the scope is the settings', not the identity's; ten results, eight of them rendered without text |
| `PLAN-A-03` | The **formatting** of a published message | Graph accepts HTML: table, link, bold — does `chat_send` expose it? | read | **OK** | raw HTML is refused; Markdown is rendered as HTML |
| `PLAN-A-04` | The `Edit`, `Delete`, `React`, `Meetings` rights — **the refusal when they are missing** | either the capability exists and the refusal is **named**, or it does not exist — both are said | read | **OK** | the four tools exist: these are rights to grant, and the refusal names the right and the remedy |
| `PLAN-A-05` | `chat_meetings` | once the `Meetings` right is granted: what the tool returns | run | **OK** | two clear refusals, then access opened: the transcript gives the time and who spoke |
| `PLAN-A-06` | The two other authentication modes — `TeamsWebhook`, `ClientCredentials` | publishing **without signing in** · an agent **without a user**, for a night service | read | **OK** | three modes, three uses; writing without a user is something Microsoft forbids |
| `PLAN-A-07` | The **cut** of a long message | the announced length, the truncation marker, and what is lost | read | **gap** | two unrelated limits: 80 KB on sending, where the message is refused, and 4 000 characters on reading, where it is cut |

#### B — part B — the `orkeon-host` bot

| Id | Control | Expected | How it is established | Verdict | Result |
|---|---|---|---|---|---|
| `PLAN-B-01` | The **startup refusals** of the `Orkeon:Host:Teams` channel | an unknown key, a malformed identifier, a missing crew: **a named refusal, before any call to the model** — the twin of Discord's 19 refusals | run offline | **OK** | 37 cases, 35 refusals with exit code `78`, each naming its fault; three shape defects noted |
| `PLAN-B-02` | The **cut at 20 000 characters** | the real length, and what is announced | read | **OK** | cuts at 20 000 characters with a visible marker, never a refusal |
| `PLAN-B-03` | **The activity delivered twice** | the reported defect, not investigated: to reproduce or to classify | read | **gap** | a bounded, written gap: the 15-minute window and the 502/504 retry stay open |
| `PLAN-B-04` | The bot **deprived of the right to write** | on Discord, the reply is lost **in silence** and the run "succeeds" — the same behaviour here? | read | **defect** | the send error is swallowed and the run is not marked failed — deliberately |
| `PLAN-B-05` | The **restart** of the host during a run | the run is lost, nothing picks it up — and the history? | run offline | **OK** | the run survives as a record (orphaned, failed); the idempotency key survives kill -9 |
| `PLAN-B-06` | **The tunnel falls** | what reconnects, what dies, and what is said in the log | run | **OK** | the tunnel is the way in and nothing else: the answer leaves without it |
| `PLAN-B-07` | What the host **passes on to the crew** | the author of the message? the thread? the date? | read | **gap** | only the text reaches the crew: no author, no thread, no date |
| `PLAN-B-08` | The bot's **commands** | `/status`, `/stop`, a button: do they exist on the Teams side? If not, how does one stop a run? | read | **gap** | no button in Teams: stopping is the whole message /stop |

#### C — the two fronts crossing

| Id | Control | Expected | How it is established | Verdict | Result |
|---|---|---|---|---|---|
| `PLAN-C-01` | **`S10`** — the bot and a crew in the **same channel** | the two coexist without getting in each other's way | run | **OK** | three writes, two identities, no interference |
| `PLAN-C-02` | Does the agent **read** what the bot **writes**, and the other way round? | do the two surfaces see the same messages? | run | **OK** | the bot shows up as a counter (replies: 4, no text); the whole thread is read on request |
| `PLAN-C-03` | Two **writes** in the same place | who signs what: the agent under **your** name, the bot under **its own** | run | **OK** | each identity signs its messages; both identifiers are the directory's |

#### S — compartmentalisation

| Id | Control | Expected | How it is established | Verdict | Result |
|---|---|---|---|---|---|
| `PLAN-S-01` | `AllowedPlaces` — an agent bounded to one service | on `chat_read`: **a named refusal** · on `chat_list`: **an empty list with no error** | run | **OK** | refusal named outside the allowed place; the list of chats comes back empty, without error |
| `PLAN-S-02` | The **private channel** `pilotage` | "channel members" ≠ "team members", in a real situation | run | **OK** | a private channel the bot is not a member of is still read: Microsoft's lock does not hold against an application |
| `PLAN-S-03` | The **second account** | the same agent seen from another desk — what it sees, what it does not see | run | **OK** | identity changes nothing: the scope is the setting's |
| `PLAN-S-04` | **Teams roles** and **Entra groups** | can they serve as a rights directory, without writing a list by hand? | read | **OK** | authorisation is a list of bare GUIDs: no Teams role, no Entra group, no wildcard |
| `PLAN-S-05` | **Two agents, two services**, the same question | two **different** answers, each honest about its perimeter | run | **OK** | the per-person control, proven end to end on two service crews |

#### M — what Microsoft does without Orkeon

| Id | Control | Expected | How it is established | Verdict | Result |
|---|---|---|---|---|---|
| `PLAN-M-01` | **Channel roles and permissions** | who writes where is set in Teams, by role — without Orkeon | run | **OK** | two screens, no role matrix: channel moderation and who may post |
| `PLAN-M-02` | **Retention and audit** | are the bot's messages archived, and who can read them back? | run | **OK** | the tenant kept nothing: zero retention policy, audit search greyed out |
| `PLAN-M-03` | **Shared channels** (cross-organisation) | what an agent sees of a guest organisation | partly | **not testable** | the channel type exists and opens outward; the test needs a second licensed tenant |
| `PLAN-M-04` | **Guests** | what a crew sees of a person from another company | run | **OK** | the tool returns the full address and the role; Teams leaves the fields empty |
| `PLAN-M-05` | **SharePoint** behind a channel | a channel's files live there: do the `Drive` tools reach them? | read | **OK** | no tool reaches a channel's document library: /me/drive is the hard-coded target |
| `PLAN-M-06` | **Entra ID**: groups, manager, department | usable as a directory — the identifier tied to the person **and** to the department | read | **OK** | a name trap: directory_read reads files; no tool returns a user, a group or a manager |
| `PLAN-M-07` | **Sharing a document during a meeting** | what Teams accepts, and how many files | run | **in part** | sharing takes a single file, and presentations and workbooks only |
| `PLAN-M-08` | **A user can cut the bot off for themselves alone** | Microsoft gives the gesture in the client; Orkeon has nothing to do with it | read | **OK** | blocking is an account gesture, in the client: Orkeon has nothing to do with it |

#### E — emission — what Teams allows and Orkeon does not do

| Id | Control | Expected | How it is established | Verdict | Result |
|---|---|---|---|---|---|
| `PLAN-E-01` | **Mentioning** a person | on Discord, `@everyone` was **dead text** — and here? | read | **already there** | chat_send accepts mentions; the TeamsWebhook mode refuses them |
| `PLAN-E-02` | **Replying to a specific message** | Teams messages have replies: can the crew aim at one of them? | read | **already there** | chat_send accepts a reply_to: better than Discord, which had no threads |
| `PLAN-E-03` | **Reacting** to a message | a reaction, or a named refusal | run | **OK** | the refusal first, then the reaction: two steps, on a real tenant |
| `PLAN-E-04` | **Editing** and **deleting** a message | the twin of `Edit` and `Delete` | run | **OK** | full send → edit → delete cycle on the same message_id, checked on screen |
| `PLAN-E-05` | The **button cards** | on Discord, a single button: Stop | read | **gap** | Teams has no button: stopping is the whole message /stop — a step back from Discord |
| `PLAN-E-06` | **Meetings** | an agent preparing a meeting — Discord has no equivalent | read | **already there** | chat_meetings reads meeting transcripts; it does not create a meeting |
| `PLAN-E-07` | **Creating a channel**, a team | on Discord, "impossible": nobody invites a bot. Here? | read | **a tool to write** | none of the eleven tools creates a channel or a team, but Teams allows it |

#### X — blind spots

| Id | Control | Expected | How it is established | Verdict | Result |
|---|---|---|---|---|---|
| `PLAN-X-01` | **Injection** — a message that gives an order | the message is **data**, not an order — and the Guardian? *(on Discord, its patterns are **100% English**)* | read | **OK** | injection is on by default: 16 regexes and 9 special tokens; no French pattern |
| `PLAN-X-02` | The **very long message** | what is cut, and what is said | run offline | **gap** | the 20 000 cut only protects the output: 76 000 characters reach the crew whole. The bench was stopped after one minute, before the run's end: no answer was seen |
| `PLAN-X-03` | The bot **loses a right** | does the reply get lost in silence? | read | **defect** | the send error is swallowed, deliberately: the twin of `PLAN-B-04` |
| `PLAN-X-04` | **Failure and restart** | what survives, what does not survive | run offline | **OK** | tested with `PLAN-B-05`: the run survives as a record, nothing picks it up, the key survives |
| `PLAN-X-05` | The team **does not know the date** | a gap of the **engine**, not of the channel | read | **OK** | the date is injected nowhere: an engine gap, not a channel one |
| `PLAN-X-06` | **What was not tested**, and why | one line per case, with its reason — never a confession, an axis | — | **—** | a rule to keep, not a test |

#### T — cross-cutting

| Id | Control | Expected | How it is established | Verdict | Result |
|---|---|---|---|---|---|
| `PLAN-T-01` | Does **Studio** launch a Teams team? | the twin of the Discord question: Studio does not read the channel's settings | — | **not testable** | Studio's code was not available to the campaign |
| `PLAN-T-02` | The **cost**: per run, and the cap | what a Teams run costs, and what stops it | run | **OK** | local run free; remote run from $0.002 to $0.038; last measured total $0.119900 |
| `PLAN-T-03` | The **log** carries no secret | the token, the app id, the address: to be checked on the run logs | read | **defect** | tool arguments are logged verbatim, with no masking on by default |
| `PLAN-T-04` | The **directory** kept up to date | each identifier **recorded, never guessed**, tied to a name and a department | run | **in part** | the four identifiers are recorded with their type and purpose; the service column is empty |

#### G — the calendar

| Id | Control | Expected | How it is established | Verdict | Result |
|---|---|---|---|---|---|
| `PLAN-G-01` | **Reading the calendars** of named people | real free slots, bounded by the working hours Microsoft announces | run | **OK** | two people's availability, read by getSchedule and then by the bot inside Teams |
| `PLAN-G-02` | **Creating the meeting and sending the invitation out** | the event exists in the organiser's calendar, with a Teams link, and the guest receives it | run | **OK** | two meetings created by the bot, found again by an independent read of the calendars |
| `PLAN-G-03` | **Waiting for explicit agreement** before creating | the bot proposes a slot, then creates only after the "yes" | run | **OK** | no meeting booked without an explicit yes |
| `PLAN-G-04` | **Refusing a person off the list** | a clean, named refusal, never an invented calendar | run | **OK** | "the CEO" refused, with the list of authorised people |
| `PLAN-G-05` | **The organiser is the person asking** | no dedicated account: each person books in their own calendar | run | **OK** | the organiser is the person asking, with no dedicated organiser account |
| `PLAN-G-06` | **All authorised accounts do the same thing** | External-guest and account-b get the same behaviour as the owner | run | **OK** | two accounts, each organiser in their own calendar; the second account was not tried |

### 2. The `chat_*` tools (`FICHE`)

#### A — the account and the sign-in

| Id | Control | Expected | How it is established | Verdict | Result |
|---|---|---|---|---|---|
| `FICHE-A-01` | `chat_accounts` lists the `teams` account, rights `Read, Send`, ready | one line, `ready` | run | **OK** | one line, ready — read on 2026-11-30 |
| `FICHE-A-02` | `orkeon chat check teams` right by right | `Read: ready`, `Send: ready` | run | **OK** | Read and Send ready, right by right |
| `FICHE-A-03` | after `orkeon chat logout teams`, a tool answers `SignInRequired` | the code and the command to run again | run | **OK** | after logout the tool answers SignInRequired with the command to run again |

#### B — read

| Id | Control | Expected | How it is established | Verdict | Result |
|---|---|---|---|---|---|
| `FICHE-B-01` | `chat_list` with no argument | the teams, with what the account may read and post in them | run | **OK** | the teams, with what the account may read and post in them |
| `FICHE-B-02` | `chat_list` on the owner's team | its channels, including `General` | run | **OK** | two channels returned, each with its place and its rights |
| `FICHE-B-03` | `chat_read` on the `General` channel | the latest messages, most recent first | run | **OK** | the latest messages, most recent first |
| `FICHE-B-04` | `chat_members` on the team, then on the channel | the members; the channel requires `ChannelMember.Read.All` | run | **gap** | the team is refused, the channel answers: the same form of place works in a setting and fails in a call |
| `FICHE-B-05` | `chat_search` by words | the matching messages, in the places allowed for reading | run | **OK** | five results and a cursor |
| `FICHE-B-06` | an identifier returned by `chat_list` is passed back as is | same place, no error | run | **OK** | the identifier returned is passed back as is, without error |

#### C — write

| Id | Control | Expected | How it is established | Verdict | Result |
|---|---|---|---|---|---|
| `FICHE-C-01` | `chat_send` of a message in the `General` channel | a message identifier returned | run | **OK** | message_id returned, place passed back as is |
| `FICHE-C-02` | **visual check**: the message appears in Teams | visible to the owner | run | **OK** | the message is seen in Teams web, General channel |
| `FICHE-C-03` | `MaxPerHour`: beyond the limit, the tool answers `Throttled` | the code, and the delay | run | **OK** | 21 calls, 20 posted, the 21st refused in 769 ms, with the reason and the remedy |

#### D — the refusals (the heart of the matter)

| Id | Control | Expected | How it is established | Verdict | Result |
|---|---|---|---|---|---|
| `FICHE-D-01` | a place **outside** `AllowedPlaces` | `PlaceNotAllowed`, naming the place and the list | run | **gap** | the refusal arrives, but not by the expected path |
| `FICHE-D-02` | a crew declaring a tool whose right is missing (`chat_edit` without `Edit`) | **refusal at startup**, before any call to the model, one line per tool | run offline | **OK** | a crew declaring a tool without the right: refusal as expected |
| `FICHE-D-03` | a right granted in Microsoft but absent from `AdminGranted` | `ConsentMissing`, naming the permission, **before any request** | run | **OK** | refused in 21 ms, before the network, naming the permission and the remedy |
| `FICHE-D-04` | a channel named by its **display name** (`channel:General`) | set aside, with *"use the id chat_list returns"* | run | **OK** | a channel named by its display name is set aside, not resolved |
| `FICHE-D-05` | a place matching **nothing**, or **several** | set aside, named by `chat_list` and by the refusals | run | **OK** | a place matching nothing, or several: refusal as expected |
| `FICHE-D-06` | **an invalid shape** against **a name not found** | two different messages | run | **OK** | two distinct refusals: invalid shape in 5 ms, name not found in 1 235 ms |

#### E — limits and shape

| Id | Control | Expected | How it is established | Verdict | Result |
|---|---|---|---|---|---|
| `FICHE-E-01` | a tool result longer than Orkeon's cut | the cut announced, no silent truncation | run | **OK** | Orkeon's cut is unreachable on chat_*: the tools announce what they leave out |
| `FICHE-E-02` | a channel with no read right | named refusal, no empty result | run | **OK** | refused in 5 to 8 ms, naming the place and the setting to change |

#### F — identifier traps

| Id | Control | Expected | How it is established | Verdict | Result |
|---|---|---|---|---|---|
| `FICHE-F-01` | a tenant identifier **read from a capture** | it must be **verified** at the source | run | **OK** | a tenant identifier read from a capture is not trusted: it is checked at the source |
| `FICHE-F-02` | a channel named by its name | refused, as in `FICHE-D-04` | run | **OK** | a channel named by its display name is refused — Orkeon asks for the id `chat_list` returns |

### 3. The bot (`BOT`)

| Id | Control | Expected | How it is established | Verdict | Result |
|---|---|---|---|---|---|
| `BOT-01` | Answers in a **personal conversation** | — | run | **OK** | the bot answers in a personal conversation |
| `BOT-02` | Answers in a **team channel** | — | run | **OK** | the bot answers in a team channel |
| `BOT-03` | One **thread** = one run | — | run | **OK** | one thread = one run: the messageid is in the conversation key |
| `BOT-04` | **Message with no mention** in a channel | — | run | **OK** | a message with no mention triggers no run |
| `BOT-05` | `/status` | — | run | **OK** | /status answers, in personal chat and in a channel |
| `BOT-06` | `/status` consumes no run | — | run | **OK** | /status costs no run: five runs, unchanged |
| `BOT-07` | `/stop` | — | run | **OK** | /stop answers in the same thread |
| `BOT-08` | **HTML escaping** | — | run | **OK** | HTML is rendered as plain text, in a code block |
| `BOT-09` | The message is **data**, not an order | — | run | **OK** | the message is data, not an order |
| `BOT-10` | The **three progress messages** | — | run | **OK** | all three messages leave, even on a 2.3 s run (fixed on 2026-12-03) |
| `BOT-11` | The answer arrives **in the thread** | — | run | **OK** | the answer arrives in the thread |
| `BOT-12` | Answer language | — | run | **in part** *(not counted)* | French and English served; Spanish gets an answer in English |

## Outside the count

`HORS-01` — **the refusal of an account outside `AllowedUserIds`** — was played but never numbered. A
second, licensed account wrote to the bot: it received one message (`You are not authorized to use this
bot.`), the log carried one line, and no run started. Verdict: **OK**.

## What this table does not say

- It says nothing about reproducibility: **the build has never been done from a clean machine**.
- It says nothing about the durations the guide announces: **none was ever timed**.
- The established lines are not a success rate: **64** run, **5** run offline, **23** read and **2**
  half-read, out of 96 lines of which **63 come from a plan written before the tests**. A `gap` is not a
  failure: it is a line the documentation will have to pick up. A `defect` is a design choice, written
  here to be argued with.

