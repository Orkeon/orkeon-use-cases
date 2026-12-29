# The `chat_*` tools

For a reader who wants their agents to read and write in Teams **under their own name**, through the
`chat_*` tools. This part is **optional**: [01](01-bot-in-teams.md) gives a bot that answers without
it. Both share the same Entra application, so doing 01 first costs nothing extra. You need
administrator rights on the tenant, and the ability to sign in as the user your agents will act as.


## 3. Register the Entra application

`https://entra.microsoft.com` → **Identity** → **Applications** → **App registrations** →
**+ New registration**.

- **Name**: `Orkeon chat`
- **Supported account types**: *Single tenant only*
- **Redirect URI**: leave empty for the device-code flow used below. If you prefer the loopback
  flow, add `http://127.0.0.1` through the **Manifest** tab, because the portal field refuses it.
- **Register**.

Copy the **Application (client) ID** — a GUID.

The form is the **New registration** blade: `Orkeon chat` in **Name**, and **Supported account
types** left on *Single tenant only*.

![**Register an application**: the name, and *Single tenant only*.](images/21-register-the-application.webp)

**Register an application**: the name, and *Single tenant only*.

## 4. Add the Microsoft Graph permissions

**API permissions** → **+ Add a permission** → **Microsoft Graph** → **Delegated permissions**.
Add these eleven:

```
Channel.ReadBasic.All
ChannelMember.Read.All
ChannelMessage.Read.All
ChannelMessage.Send
Chat.Create
Chat.Read
ChatMessage.Send
Team.ReadBasic.All
User.Read
User.ReadBasic.All
offline_access
```

`offline_access` is what lets the sign-in survive; without it you re-authenticate constantly.

Start with this list and widen later if you need to. Each widening requires a new sign-in, and
Orkeon refuses to start a crew that declares a tool whose permission you have not granted.

The panel that opens is **Request API permissions**: pick the **Microsoft Graph** tile in the list of
APIs, then **Delegated permissions**, then the eleven above.

![**Request API permissions**: the Microsoft Graph tile, then *Delegated permissions* or *Application permissions*.](images/22-request-a-permission.webp)

**Request API permissions**: the Microsoft Graph tile, then *Delegated permissions* or *Application permissions*.

## 5. Grant admin consent

On **API permissions**, at the bottom of the page, click **Grant admin consent for \<your
domain\>** → **Yes**.

Every permission must turn green and read *Granted for …*.

![The granted permissions, and **Grant admin consent** beside them.](images/23-the-granted-permissions.webp)

The granted permissions, and **Grant admin consent** beside them.

## 6. Turn off the tenant's security defaults

Do this **before** the first sign-in.

`https://entra.microsoft.com` → **Identity** → **Overview** → **Properties** tab → scroll to the
very bottom → **Manage security defaults** → set to **Disabled**, pick a reason, write a motive,
**Save**, then click **Disable** on the banner that appears.

The panel that opens is **Security defaults**: set the menu to *Disabled (not recommended)*, then pick
a reason and write a motive. Entra answers with a warning — *With security defaults disabled, your
organization is vulnerable to common identity-related attacks* — and it is right.

This lowers your tenant's protection, so read
[Security defaults](04-test-report-and-limits.md#security-defaults-what-you-are-trading) before you do it, and
[turn them back on](01-bot-in-teams.md#putting-the-tenant-back) when you are done.

## 7. Declare the account in Orkeon's settings

In your Orkeon settings file, under `Orkeon:Tools:Chat:Accounts`:

```json
{
  "Orkeon": {
    "Tools": {
      "Chat": {
        "Accounts": {
          "teams": {
            "Provider": "Teams",
            "Rights": "Read, Send",
            "Auth": {
              "Method": "OAuth2",
              "ClientId": "<application client id>",
              "Tenant": "<tenant id>",
              "AdminGranted": ["ChannelMessages", "ChannelMembers"]
            },
            "Read": { "AllowedPlaces": ["team:<TeamName>"] },
            "Send": {
              "AllowedPlaces": ["team:<TeamName>/channel:<channel id>"],
              "MaxPerHour": 20
            }
          }
        }
      }
    }
  }
}
```

The keys that matter: `Provider` is `Teams` (or `TeamsWebhook` to post into one place with no
sign-in) · `Rights` is one or more of `Read`, `Send`, `Edit`, `Delete`, `React`, `Meetings` ·
`Auth.Method` is `OAuth2` (a person signs in, the default) or `ClientCredentials` (the application
signs in as itself) · `AdminGranted` lists what your administrator actually consented to, from
`ChannelMessages`, `ChannelEdit`, `Meetings` and `ChannelMembers` — each one adds its scope to the
next sign-in · `Read.AllowedPlaces` and `Send.AllowedPlaces` are empty by default, and **empty
means none**, not all · `Cloud` is `Global` by default, and also accepts `UsGov` and `UsGovDoD`
(`China` is refused).

Orkeon refuses a crew that declares a tool whose right is not granted.

Designate a channel by its **identifier**, never by its display name — see
[A channel has two names](04-test-report-and-limits.md#a-channel-has-two-names).

Once you have signed in, do not edit `Rights` or `AdminGranted`: either one disconnects the
account, and you re-run `orkeon chat login teams`.

## 8. Sign in

```
orkeon chat login teams --device-code
```

The terminal prints a nine-character code and `https://login.microsoft.com/device`. Open that
address on your PC, enter the code, and sign in with the **administrator** account.

This is the window you will get — Microsoft's *Enter the code to allow access*, one empty **Code**
field and a **Next** button — and it is your work account it asks for, not a personal Microsoft
account, which would be refused.

![Microsoft's *Enter the code to allow access*: one **Code** field, and it is your work account it asks for.](images/20-sign-in-with-a-code.webp)

Microsoft's *Enter the code to allow access*: one **Code** field, and it is your work account it asks for.

Open the browser page **before** running the command: the code is short-lived.

Outside the `settings/` folder, always pass `-s`:

```
orkeon chat check teams -s /path/to/your/appsettings.json
```

Without it Orkeon reads the global settings and answers *No chat account is configured* while your
account sits in the file you meant. A successful check answers `Read: ready` and `Send: ready`.

The daemon has no terminal and never opens a sign-in, so sign in beforehand, on the same machine.

## 9. Optional — meeting transcripts

Only if you want `chat_meetings`.

`https://admin.teams.microsoft.com` → **Meetings** → **Meeting settings** → section
**Transcript API access** → the **Microsoft Graph access** line → **On**; then, on that **same
line**, click **Configure** — a panel opens on the right → **Include speaker attribution** →
**On** → **Apply** → **Save**.

Both switches are tenant-wide, and Microsoft warns they expose personal or sensitive information.
Turn them back off when you are done.

---

**Next:** [03 — the crew and the memory](03-crew-and-memory.md)
**Back to:** [00 — start here](00-start-here.md)
