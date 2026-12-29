#!/usr/bin/env python3
"""MCP server "calendar" — TEAMS-01 campaign.

Gives the crew two moves Orkeon cannot do natively:

  - `availability`  : read the common free slots of named people, on a given day;
  - `create_meeting`: create the meeting in the requester's calendar, with a Teams link,
                      and let Microsoft send the invitations to the named people.

Protocol: MCP over stdio — JSON-RPC 2.0, one line per message, on standard input and standard
output. Nothing else may write to stdout (errors go to stderr).

Authentication: Microsoft Graph application token (client credentials), on an Entra application
of your tenant that carries `Calendars.ReadWrite` as an application permission. The secret is
read from an environment variable, never written to disk.

    ORKEON_TEAMS_APP_SECRET

The tenant, the application and the list of people come from `calendar-config.json`, placed next to
this script — copy `calendar-config.example.json` and fill it in.

The process is started by the Orkeon host, which passes it its own environment
(`StdioMcpTransport.StartProcess`, `UseShellExecute = false`).

SCOPE. The `Calendars.ReadWrite` permission as **application** grants the right to read and write
**all** the calendars of the tenant. The program only uses it for the accounts in `ACCOUNTS`
below: any other named person is refused. It is a precaution on our side — Microsoft itself has
no allow-list here.
"""

from __future__ import annotations

import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo

# ---------------------------------------------------------------- configuration

# Nothing is hard-coded here. The tenant, the application and the list of people come from a JSON
# file placed next to this script, or from the environment variables that override it. That file
# is not versioned: it carries identifiers that are yours, and the list of people this program is
# allowed to name.

CONFIG_PATH = os.environ.get(
    "ORKEON_CALENDAR_CONFIG",
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "calendar-config.json"),
)


def _load_config() -> dict:
    try:
        with open(CONFIG_PATH, encoding="utf-8") as stream:
            return json.load(stream)
    except FileNotFoundError:
        raise SystemExit(
            f"missing configuration: {CONFIG_PATH}\n"
            "Copy calendar-config.example.json to calendar-config.json, then fill it in."
        )
    except json.JSONDecodeError as error:
        raise SystemExit(f"{CONFIG_PATH} is not valid JSON: {error}")


_CONFIG = _load_config()

TENANT = os.environ.get("ORKEON_CALENDAR_TENANT") or _CONFIG.get("tenant") or ""
CLIENT_ID = os.environ.get("ORKEON_CALENDAR_CLIENT_ID") or _CONFIG.get("client_id") or ""
SECRET_ENV = _CONFIG.get("secret_env") or "ORKEON_TEAMS_APP_SECRET"

# The only accounts this program looks at, and the only ones it may name. Written by hand,
# deliberately: no directory is queried.
# The keys below are the ones the configuration file carries. The template and this program name
# them the same way: change one and you change the other.
ACCOUNTS = _CONFIG.get("accounts") or []

for _value, _name in ((TENANT, "tenant"), (CLIENT_ID, "client_id")):
    if not _value:
        raise SystemExit(f"{CONFIG_PATH}: '{_name}' is empty or missing.")
if not ACCOUNTS:
    raise SystemExit(
        f"{CONFIG_PATH}: 'accounts' is empty — the program could not name anyone."
    )

GRAPH = "https://graph.microsoft.com/v1.0"
AUTHORITY = f"https://login.microsoftonline.com/{TENANT}/oauth2/v2.0/token"

TIMEZONE = _CONFIG.get("timezone") or "Europe/Paris"
DAY_START = _CONFIG.get("day_start", 9)    # local time
DAY_END = _CONFIG.get("day_end", 18)       # local time
STEP_MINUTES = _CONFIG.get("step_minutes", 30)  # slot granularity


def note(message: str) -> None:
    """Logs to stderr — never to stdout, which carries the protocol."""
    print(f"[calendar] {message}", file=sys.stderr, flush=True)


# ---------------------------------------------------------------- person resolution

def _normalize(text: str) -> str:
    return " ".join(text.strip().lower().replace("_", " ").replace("-", " ").split())


def resolve_person(asked: str) -> dict:
    """Returns the allow-list account matching `asked`.

    Accepts a usual name ("camille", "me") or the Entra identifier as is — it is what the
    crew receives at the top of the message from the person who writes.
    """
    raw = (asked or "").strip()
    if not raw:
        raise ValueError("no person was named")

    # 1. The Entra identifier, as the crew receives it at the top of the message.
    for account in ACCOUNTS:
        if raw.lower() == account["id"].lower():
            return account

    # 2. An address: accepted only if it is that of an account on the list. An unknown
    #    address — an invitee's, for example — is refused rather than matched to a name.
    if "@" in raw:
        for account in ACCOUNTS:
            if raw.lower() == account["address"].lower():
                return account
        raise ValueError(
            f"the address \"{raw}\" is not that of an allowed account. "
            "The allowed accounts are: "
            + ", ".join(a["address"] for a in ACCOUNTS) + "."
        )

    # 3. A usual name: the key, the label, or one of the names the employee uses.
    needle = _normalize(raw)
    for account in ACCOUNTS:
        for label in (account["key"], account["label"], *account["names"]):
            word = _normalize(label)
            if needle == word or re.search(rf"\b{re.escape(word)}\b", needle):
                return account

    known = ", ".join(a["label"] for a in ACCOUNTS)
    raise ValueError(
        f"\"{raw}\" is not in the list of allowed people ({known}). "
        "Ask the user to name one of these people."
    )


# ---------------------------------------------------------------- dates and durations

OFFSETS = {
    "today": 0, "this day": 0, "this morning": 0, "this afternoon": 0,
    "tomorrow": 1, "day after tomorrow": 2,
}


def today():
    return datetime.now(ZoneInfo(TIMEZONE)).date()


def parse_day(value) -> str:
    """Returns a YYYY-MM-DD date, from a written date or a word ("today", "tomorrow")."""
    text = str(value or "").strip().lower().replace("’", "'")
    if not text:
        raise ValueError("no day was given: ask the user for one")

    found = re.search(r"(\d{4})-(\d{2})-(\d{2})", text)
    if found:
        return found.group(0)

    found = re.search(r"(\d{1,2})/(\d{1,2})/(\d{4})", text)
    if found:
        return f"{found.group(3)}-{int(found.group(2)):02d}-{int(found.group(1)):02d}"

    # The longest phrase first: "the day after tomorrow" also contains "tomorrow".
    for word, offset in sorted(OFFSETS.items(), key=lambda item: -len(item[0])):
        if re.search(rf"\b{word}\b", text):
            return (today() + timedelta(days=offset)).isoformat()

    raise ValueError(
        f"I did not understand the day \"{value}\": give it as YYYY-MM-DD, "
        "or say \"today\" or \"tomorrow\""
    )


CLOCK = re.compile(r"(?<!\d)(\d{1,2})\s*(?:[h:]\s*(\d{2})?\s*([ap]m)?|([ap]m))(?![a-z\d])", re.IGNORECASE)


def parse_start(value) -> str:
    """Returns a YYYY-MM-DDTHH:MM start, from "2026-12-10T14:00", "tomorrow 14:00", "2 pm"…"""
    text = str(value or "").strip()
    if not text:
        raise ValueError("no start was given")
    # A full ISO date-time with an offset names an instant: it is brought to the calendar's zone.
    found = re.search(r"(\d{4}-\d{2}-\d{2}T\d{2}:\d{2})(?::\d{2}(?:\.\d+)?)?(Z|[+-]\d{2}:?\d{2})?$", text, re.IGNORECASE)
    if found and found.group(2):
        offset = "+0000" if found.group(2) in "Zz" else found.group(2).replace(":", "")
        instant = datetime.strptime(found.group(1).upper() + offset, "%Y-%m-%dT%H:%M%z")
        return instant.astimezone(ZoneInfo(TIMEZONE)).strftime("%Y-%m-%dT%H:%M")
    if found:
        text = found.group(1)
    text = re.sub(r"(?<![a-z])([ap])\.\s?m\b\.?", r"\1m", text, flags=re.IGNORECASE)
    clock = CLOCK.search(text)
    if not clock:
        raise ValueError(f"I did not understand the time \"{value}\": give it as 14:00")
    hour, minute = int(clock.group(1)), int(clock.group(2) or 0)
    half = (clock.group(3) or clock.group(4) or "").lower()
    if half and 1 <= hour <= 12:
        hour = hour % 12 + (12 if half == "pm" else 0)
    elif half:
        hour = 24
    if hour > 23 or minute > 59:
        raise ValueError(f"\"{value}\" is not a time of day: give it as 14:00")
    # A time on its own ("14:00", "at 14:00") counts for today: that is what the employee means.
    # Any other words name a day: one that is not understood is refused, never replaced by today.
    rest = (text[:clock.start()] + " " + text[clock.end():]).strip(" ,.").lower()
    the_day = today().isoformat() if rest in ("", "at") else parse_day(rest)
    return f"{the_day}T{hour:02d}:{minute:02d}"


def parse_duration(value) -> int:
    """Returns a duration in minutes, from 60, "60", "1 hour", "1h30", "90 minutes"."""
    if value in (None, ""):
        return 60
    text = str(value).strip().lower()
    if text.isdigit():
        return int(text)
    if re.search(r"\d[.,]\d", text):
        raise ValueError(f"I did not understand the duration \"{value}\": give it in whole minutes")
    hours = re.search(r"(\d+)\s*h(?:ours?)?\s*(\d{1,2})?", text)
    if hours:
        return int(hours.group(1)) * 60 + int(hours.group(2) or 0)
    mins = re.search(r"(\d+)\s*(?:min|minutes?)", text)
    if mins:
        return int(mins.group(1))
    digits = re.search(r"(\d+)", text)
    if digits:
        return int(digits.group(1))
    raise ValueError(f"I did not understand the duration \"{value}\": give it in minutes")


def resolve_people(people) -> list:
    if isinstance(people, str):
        people = [people]
    if not isinstance(people, list) or not people:
        raise ValueError("the list of people is empty")
    seen, accounts = set(), []
    for name in people:
        account = resolve_person(str(name))
        if account["id"] not in seen:
            seen.add(account["id"])
            accounts.append(account)
    return accounts


# ---------------------------------------------------------------- Microsoft Graph

_token = {"value": None}


def token() -> str:
    """Application token, kept in memory for the lifetime of the process."""
    if _token["value"]:
        return _token["value"]
    secret = os.environ.get(SECRET_ENV)
    if not secret:
        raise RuntimeError(
            f"the environment variable {SECRET_ENV} is missing: "
            "the MCP server cannot authenticate with Microsoft."
        )
    body = urllib.parse.urlencode({
        "client_id": CLIENT_ID,
        "client_secret": secret,
        "scope": "https://graph.microsoft.com/.default",
        "grant_type": "client_credentials",
    }).encode()
    req = urllib.request.Request(
        AUTHORITY, data=body,
        headers={"Content-Type": "application/x-www-form-urlencoded"},
    )
    try:
        with urllib.request.urlopen(req, timeout=30) as response:
            _token["value"] = json.loads(response.read())["access_token"]
    except urllib.error.HTTPError as error:
        detail = error.read().decode("utf-8", "replace")
        try:
            payload = json.loads(detail)
            detail = f"{payload.get('error')} — {payload.get('error_description', '').splitlines()[0]}"
        except Exception:
            pass
        raise RuntimeError(
            f"Microsoft refused the authentication of the application {CLIENT_ID} "
            f"({error.code}): {detail}"
        ) from None
    return _token["value"]


def graph(method: str, path: str, body=None) -> dict:
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(
        f"{GRAPH}{path}", data=data, method=method,
        headers={
            "Authorization": f"Bearer {token()}",
            "Content-Type": "application/json",
            "Accept": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=60) as response:
            raw = response.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as error:
        detail = error.read().decode("utf-8", "replace")
        try:
            detail = json.loads(detail)["error"]["message"]
        except Exception:
            pass
        raise RuntimeError(f"Microsoft refused the request ({error.code}): {detail}") from None


# ---------------------------------------------------------------- slots

def _to_minutes(clock: str) -> int:
    h, m = clock.split(":")[:2]
    return int(h) * 60 + int(m)


def _to_clock(minutes: int) -> str:
    return f"{minutes // 60:02d}:{minutes % 60:02d}"


def free_slots(people: list, the_day: str, wanted_minutes: int) -> list:
    """Ranges where everyone is free, within the working day."""
    response = graph("POST", f"/users/{people[0]['address']}/calendar/getSchedule", {
        "schedules": [c["address"] for c in people],
        "startTime": {"dateTime": f"{the_day}T00:00:00", "timeZone": TIMEZONE},
        "endTime": {"dateTime": f"{the_day}T23:59:00", "timeZone": TIMEZONE},
        "availabilityViewInterval": STEP_MINUTES,
    })

    views, working = [], None
    for entry in response.get("value", []):
        view = entry.get("availabilityView")
        if view is None:
            raise RuntimeError(
                f"the calendar of {entry.get('scheduleId')} did not answer: "
                f"{json.dumps(entry.get('error', {}), ensure_ascii=False)}"
            )
        views.append(view)
        # The working hours Microsoft announces for the mailbox: we stick to them rather than
        # assume an office day. The widest wins, so as not to propose anything impossible.
        hours_range = entry.get("workingHours") or {}
        if hours_range.get("startTime") and hours_range.get("endTime"):
            work_start = _to_minutes(hours_range["startTime"][:5])
            work_end = _to_minutes(hours_range["endTime"][:5])
            working = (min(working[0], work_start), max(working[1], work_end)) if working \
                else (work_start, work_end)

    if not views:
        raise RuntimeError("no calendar answered")

    total = min(len(v) for v in views)
    lower = working[0] if working else DAY_START * 60
    upper = working[1] if working else DAY_END * 60
    first = lower // STEP_MINUTES
    last = upper // STEP_MINUTES
    needed = max(1, -(-wanted_minutes // STEP_MINUTES))

    runs, current = [], None
    for i in range(first, min(last, total)):
        if all(v[i] == "0" for v in views):
            current = i if current is None else current
        else:
            if current is not None and i - current >= needed:
                runs.append((current, i))
            current = None
    if current is not None and min(last, total) - current >= needed:
        runs.append((current, min(last, total)))

    return (
        [(_to_clock(a * STEP_MINUTES), _to_clock(b * STEP_MINUTES)) for a, b in runs],
        (_to_clock(lower), _to_clock(upper)),
    )


# ---------------------------------------------------------------- the two tools

def tool_availability(arguments: dict) -> str:
    people = resolve_people(arguments.get("people"))
    the_day = parse_day(arguments.get("day"))
    mins = parse_duration(arguments.get("duration_minutes"))

    names = " and ".join(c["label"] for c in people)
    slots, (opening, closing) = free_slots(people, the_day, mins)

    if not slots:
        return (
            f"No free slot of {mins} minutes in common for {names} on {the_day}, "
            f"between {opening} and {closing}. Propose another day or a shorter duration."
        )

    listing = "; ".join(f"{a}–{b}" for a, b in slots)
    return (
        f"Availability of {names} on {the_day} (working hours {opening}–{closing}): "
        f"common free slots of {mins} minutes — {listing}.\n"
        "Propose a precise slot to the user and wait for their agreement before creating the meeting."
    )


def tool_create_meeting(arguments: dict) -> str:
    organiser = resolve_person(arguments.get("organiser"))
    people = resolve_people(arguments.get("people"))
    start_at = parse_start(arguments.get("start"))
    mins = parse_duration(arguments.get("duration_minutes"))
    subject = str(arguments.get("subject") or "Meeting").strip()

    invitees = [c for c in people if c["id"] != organiser["id"]]
    if not invitees:
        raise ValueError("no one to invite: the organiser does not invite themselves")

    total = int(start_at[11:13]) * 60 + int(start_at[14:16]) + mins
    end = f"{start_at[:11]}{total // 60:02d}:{total % 60:02d}:00"

    event = graph("POST", f"/users/{organiser['address']}/events", {
        "subject": subject,
        "start": {"dateTime": f"{start_at}:00", "timeZone": TIMEZONE},
        "end": {"dateTime": end, "timeZone": TIMEZONE},
        "attendees": [
            {"emailAddress": {"address": c["address"], "name": c["label"]}, "type": "required"}
            for c in invitees
        ],
        "isOnlineMeeting": True,
        "onlineMeetingProvider": "teamsForBusiness",
    })

    link = (event.get("onlineMeeting") or {}).get("joinUrl", "")
    names = ", ".join(c["label"] for c in invitees)
    return (
        f"Meeting created in the calendar of {organiser['label']}: \"{subject}\", "
        f"on {start_at[:10]} from {start_at[11:16]} to {end[11:16]}.\n"
        f"Invitations sent by Microsoft to {names}.\n"
        f"Teams link: {link}\n"
        "Tell the user: the meeting is in their calendar, the invitations have gone out."
    )


TOOLS = [
    {
        "name": "availability",
        "description": (
            "Reads the calendars of named people and returns the free slots they have in common "
            "on one day. Use it BEFORE proposing a meeting time. "
            "Only accepts the people on the allowed list."
        ),
        "inputSchema": {
            "type": "object",
            "properties": {
                "people": {
                    "type": "array",
                    "items": {"type": "string"},
                    "description": "The names of the people, for example [\"Camille\", \"Dominique\"].",
                },
                "day": {
                    "type": "string",
                    "description": "The day to look at, as YYYY-MM-DD.",
                },
                "duration_minutes": {
                    "type": "integer",
                    "description": "The wanted duration in minutes (60 by default).",
                },
            },
            "required": ["people", "day"],
        },
    },
    {
        "name": "create_meeting",
        "description": (
            "Creates the meeting in the organiser's calendar and has Microsoft send the "
            "invitations. Only call it AFTER the user has explicitly agreed to the slot. "
            "The organiser is the person who writes: pass their identifier as it is."
        ),
        "inputSchema": {
            "type": "object",
            "properties": {
                "organiser": {
                    "type": "string",
                    "description": (
                        "The organiser: the identifier received at the top of the message from "
                        "the person who writes, or their name (\"me\")."
                    ),
                },
                "people": {
                    "type": "array",
                    "items": {"type": "string"},
                    "description": "The people to invite, for example [\"Camille\", \"Unknown Test\"].",
                },
                "start": {
                    "type": "string",
                    "description": "The start of the meeting, as YYYY-MM-DDTHH:MM.",
                },
                "duration_minutes": {
                    "type": "integer",
                    "description": "The duration in minutes (60 by default).",
                },
                "subject": {
                    "type": "string",
                    "description": "The subject of the meeting.",
                },
            },
            "required": ["organiser", "people", "start", "subject"],
        },
    },
]

FUNCTIONS = {"availability": tool_availability, "create_meeting": tool_create_meeting}


# ---------------------------------------------------------------- MCP protocol

def send(payload: dict) -> None:
    sys.stdout.write(json.dumps(payload) + "\n")
    sys.stdout.flush()


def reply(identifier, result=None, error=None) -> None:
    message = {"jsonrpc": "2.0", "id": identifier}
    if error is not None:
        message["error"] = error
    else:
        message["result"] = result
    send(message)


def serve() -> int:
    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        try:
            message = json.loads(line)
        except ValueError:
            note(f"unreadable message ignored: {line[:120]}")
            continue

        method, identifier = message.get("method"), message.get("id")

        if method == "initialize":
            reply(identifier, {
                "protocolVersion": "2024-11-05",
                "capabilities": {"tools": {}},
                "serverInfo": {"name": "calendar", "version": "1.0"},
            })
        elif method in ("notifications/initialized", "initialized"):
            continue
        elif method == "tools/list":
            reply(identifier, {"tools": TOOLS})
        elif method == "tools/call":
            params = message.get("params") or {}
            name = params.get("name")
            arguments = params.get("arguments") or {}
            function = FUNCTIONS.get(name)
            if function is None:
                reply(identifier, {"content": [{"type": "text", "text": f"unknown tool: {name}"}],
                                   "isError": True})
                continue
            try:
                text = function(arguments)
                reply(identifier, {"content": [{"type": "text", "text": text}]})
            except Exception as error:  # returned to the crew, never fatal
                note(f"{name}: {error}")
                reply(identifier, {"content": [{"type": "text", "text": f"Failed: {error}"}],
                                   "isError": True})
        elif identifier is not None:
            reply(identifier, error={"code": -32601, "message": "method not found"})
    return 0


if __name__ == "__main__":
    raise SystemExit(serve())
