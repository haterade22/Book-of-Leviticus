#!/usr/bin/env python3
"""The task ledger: every message the maintainer types in any chat of this project is a row, with no model writing it.

The maintainer, 2026-12-18: "Implement a system, preferred on the local machine like TAOM does, to not ever lose context/memory
and never forget about a task." TAOM's ledger was written by the model, and 13 messages were missed. Here `sync` reads the
Claude Code transcripts and writes each message of his by itself; the model only gives each message a verdict, and a Stop hook
refuses to let a chat end while a message of that chat has none.

DATA  (never in git: his messages are private)  folder LEVI_TASKS, else D:/LEVI-Data/tasks
  ledger.jsonl      append-only events (msg, verdict, task, update, close, drop, agent), one JSON per line, ASCII, LF. Written under
                    a lock, flushed and fsynced. The state is ALWAYS computed by replaying it.
  sync-state.json   a CACHE: byte offset and line number per transcript. Losing it costs time (a rescan), never duplicates:
                    a message is identified by its session id + the row's uuid (else the line number).
  hook-runs.jsonl   one row for each run of a hook (result pass, block, escaped, error)

COMMANDS  (exit 0 ok, 1 a finding or a refusal, 2 cannot run)
  sync [--session ID]                        read the new bytes of every transcript; new messages become M<n>
  verdict M1 M2-M9 <kind> [value] [--note --of --quote --parts N --task T --replaces R --fault --missed-by CHECK]
                                             kind: task T<n> | done <proof> | answered "answer: <text>" | rule <file> | context --of M<n> | dropped <reason>
  note "<text>"                              a message by hand (for a tool whose chat has no adapter)
  add "<title>" --next "..." --p 1 --due D [--from M1,M2] [--owner] [--kind task|question|rule] [--program] [--every 7d]
      [--keep T1 --finish T2 --park T3=DATE]  a new P0/P1 task or a program is refused until each older open one has a decision
  update T1 [--state --next --p --due --note --title --owner --program --keep --finish --park]
  park T1 --until DATE --waits "..." [--reason]   back by itself on DATE (BACK FROM PARKING); at most 5 rows a day
  program T5 [--before T1,T2] [--keep ...] [--park T3=DATE,...]   record the decisions for a big push
  close T1 --proof "..."                     a commit on origin/main, vX.Y.Z of CHANGELOG.md, a file, issue #N, game: "<line>"
  drop T1 --reason "..."
  list [--all] [--missing]   show T1|M1   find WORDS   brief [--session ID] [--cap N]   import FILE   status
  render (the view block in the memory file)   board (board.html)   verdicts --review [--day D]
  audit [--issue] [--log F] [--exit0]   restore-drill   repair [--accept]   install (prints the hook block and the PowerShell that registers the task)
  hook session-start | hook stop             the Claude Code hooks (JSON on stdin; they fail OPEN)
Tests: tools/test_task_ledger.py. Reference: docs/reference/task-ledger.md.
"""
import argparse
import datetime as dt
import glob
import hashlib
import json
import os
import re
import html
import subprocess
import sys
import tempfile
import time

sys.dont_write_bytecode = True

HOME = os.path.expanduser("~")
TOOLS = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(TOOLS)
SELF = os.path.join(TOOLS, "task_ledger.py").replace("\\", "/")
PYTHON = "C:/Python314/python"
UTC = dt.timezone.utc
NO_WINDOW = getattr(subprocess, "CREATE_NO_WINDOW", 0)

TEXT_CAP = 2000
STATES = ("open", "running", "waiting-owner", "waiting-other", "parked", "done", "dropped")
LIVE_STATES = ("open", "running", "waiting-owner", "waiting-other", "parked")
WORKING_STATES = ("open", "running", "waiting-other")             # what the brief lists as TASKS


def known_state(state):
    """A saved state in today's words: until 2026-12-23 the state "waiting-owner" carried the maintainer's first name."""
    return "waiting-owner" if str(state).startswith("waiting-") and state not in STATES else state


TASK_KINDS = ("task", "question", "rule")                         # only a task counts as open work
HOOK_LOCK_WAIT = 2.0                                              # s a hook waits for the lock (the Stop hook is killed after 10 s)
MAX_DOING = 3                                                     # P0/P1 tasks in state running at one time
MAX_PARKED_PER_DAY = 5                                            # rows that may return on one day
PROGRAM_PRIORITY = 2                                              # a program waits for a decision on every older P0-P2 task
VERDICT_KINDS = ("task", "done", "answered", "rule", "context", "dropped")
# Claude Code names a project folder after its path: every other character than a letter or a digit is a "-".
PROJECT_FOLDER = re.sub(r"[^A-Za-z0-9]", "-", os.path.join(HOME, "source", "repos", "Achaea"))
PROJECT_FOLDER = PROJECT_FOLDER[:1].lower() + PROJECT_FOLDER[1:]
PROJECT_PREFIX = PROJECT_FOLDER.lower()                     # compared in lower case: Claude Code writes both C-- and c--
STOP_GRACE = 20                                             # seconds a message that arrived after the final reply is exempt
AGENT_UNKNOWN_AFTER = 2 * 3600
AGENT_RELEVANT = 3 * 86400                                  # an unended agent older than this is history, not a finding

SECRETS = re.compile(
    r"https?://[\w.-]*discord(?:app)?\.com/api/webhooks/\S+|discord(?:app)?\.com/api/webhooks/\S+"
    r"|\b(?:ghp|gho|ghu|ghs|ghr|github_pat)_\w{10,}|\bsk-[\w-]{16,}|\bAKIA[0-9A-Z]{12,}"
    r"|\bAIza[\w-]{20,}|\bxox[abpr]-[\w-]{8,}|\beyJ[\w-]{12,}\.[\w.-]+|\b[MNO][\w-]{23,}\.[\w-]{6}\.[\w-]{20,}"
    r"|-----BEGIN [A-Z ]*PRIVATE KEY.*|(?i:\bbearer\s+)[\w+/.=-]{16,}"
    r"|(?i:(?:password|passwd|api[_-]?key|secret|token)[\"']?\s*[=:]\s*[\"']?)[\w+/.=-]{16,}")
LONG_TOKEN = re.compile(r"(?<![\w/.-])[A-Za-z0-9_-]{40,}(?![\w/.-])")
# A block that is wholly machine text. `<ide_*>` and `<system-reminder>` are NOT here: they are stripped from a message and the rest
# of his text is kept; `<command-*>` is a slash command: its name and its arguments are kept (his words must never be lost).
MACHINE_LEAD = re.compile(r"\s*<(?:browser_instruction|local-command-\w+|task-notification|cross-session|agent-message|bash-\w+)\b")
COMMAND_LEAD = re.compile(r"\s*<command-(?:message|name|args)\b")
COMMAND_NAME = re.compile(r"<command-name>\s*(.*?)\s*</command-name>", re.S)
COMMAND_ARGS = re.compile(r"<command-args>(.*?)</command-args>", re.S)
# "Caveat:" is machine text only in the exact form Claude Code writes it.
MACHINE_TEXT = ("[SYSTEM NOTIF", "[Cross-session", "Tool loaded", "[Request interrupted",
                "Caveat: The messages below were generated by the user while running local commands", "<cross-session")
INLINE_MACHINE = re.compile(r"<system-reminder>.*?</system-reminder>|<ide_\w+>.*?</ide_\w+>", re.S)


# ---------------------------------------------------------------------------------------------------------------- places

REAL_DATA = "D:/LEVI-Data/tasks"


def data_dir():
    return os.environ.get("LEVI_TASKS") or REAL_DATA


def redirected():
    """True when the data folder is another one than the real one (a test). Then the view and the backup are not the real ones
    either: on 2026-12-18 a test that set only LEVI_TASKS wrote its one row into the maintainer's open-tasks.md."""
    return os.path.normcase(os.path.abspath(data_dir())) != os.path.normcase(os.path.abspath(REAL_DATA))


def backup_dir():
    return os.environ.get("LEVI_TASKS_BACKUP") or (data_dir().rstrip("/\\") + "-backup" if redirected() else
                                                   os.path.join(HOME, "AppData", "Local", "LEVI", "tasks-backup"))


def projects_root():
    return os.environ.get("CLAUDE_PROJECTS_DIR") or os.path.join(HOME, ".claude", "projects")


def view_path():
    if os.environ.get("LEVI_TASKS_VIEW"):
        return os.environ["LEVI_TASKS_VIEW"]
    if redirected() and not os.environ.get("CLAUDE_PROJECTS_DIR"):
        return os.path.join(data_dir(), "open-tasks.md")
    return os.path.join(projects_root(), PROJECT_FOLDER, "memory", "open-tasks.md")


def settings_path():
    return os.environ.get("LEVI_TASKS_SETTINGS") or os.path.join(os.path.dirname(ROOT), ".claude", "settings.json").replace("\\", "/")


def repo_root():
    return os.environ.get("LEVI_TASKS_REPO") or ROOT


def ledger_path():
    return os.path.join(data_dir(), "ledger.jsonl")


def state_path():
    return os.path.join(data_dir(), "sync-state.json")


def runs_path():
    return os.path.join(data_dir(), "hook-runs.jsonl")


def transcript_files():
    """Every transcript *.jsonl directly in a project folder of this project (case-insensitive: C-- and c-- both exist)."""
    root = projects_root()
    found = []
    try:
        names = sorted(os.listdir(root))
    except OSError:
        return found
    for name in names:
        if name.lower().startswith(PROJECT_PREFIX) and os.path.isdir(os.path.join(root, name)):
            found.extend(sorted(glob.glob(os.path.join(root, name, "*.jsonl"))))
    return found


def in_project(path):
    parent = os.path.basename(os.path.dirname(os.path.abspath(path)))
    return parent.lower().startswith(PROJECT_PREFIX)


# ------------------------------------------------------------------------------------------------------------------ time

def now_utc():
    forced = os.environ.get("LEVI_TASKS_NOW")
    if forced:
        return parse_iso(forced)
    return dt.datetime.now(UTC).replace(microsecond=0)


def iso(when):
    return when.astimezone(UTC).strftime("%Y-%m-%dT%H:%M:%SZ")


def parse_iso(text):
    """An ISO time to an aware UTC datetime; None when it is not one."""
    if not isinstance(text, str):
        return None
    try:
        when = dt.datetime.fromisoformat(text.strip().replace("Z", "+00:00"))
    except ValueError:
        return None
    return when.astimezone(UTC) if when.tzinfo else when.replace(tzinfo=UTC)


def _sunday(year, month, nth):
    day = dt.date(year, month, 1)
    day += dt.timedelta(days=(6 - day.weekday()) % 7)
    return day + dt.timedelta(weeks=nth - 1)


def central_offset(when_utc):
    """-5 hours in US daylight time (second Sunday of March 02:00 to first Sunday of November 02:00), else -6."""
    year = when_utc.year
    start = dt.datetime.combine(_sunday(year, 3, 2), dt.time(8, 0), UTC)
    end = dt.datetime.combine(_sunday(year, 11, 1), dt.time(7, 0), UTC)
    return -5 if start <= when_utc < end else -6


def to_central(when_utc):
    return when_utc + dt.timedelta(hours=central_offset(when_utc))


def cst(text):
    """'MM-DD HH:MM' in Central time of an ISO UTC string."""
    when = parse_iso(text)
    return to_central(when).strftime("%m-%d %H:%M") if when else str(text)[:16]


def parse_due(text):
    """A due time to UTC. A date alone is the end of that day, and a time without a zone is Central."""
    if not text:
        return None
    text = text.strip()
    if re.fullmatch(r"\d{4}-\d\d-\d\d", text):
        text += "T23:59:59"
    try:
        when = dt.datetime.fromisoformat(text.replace("Z", "+00:00"))
    except ValueError:
        return None
    if when.tzinfo:
        return when.astimezone(UTC)
    guess = when.replace(tzinfo=UTC) - dt.timedelta(hours=-5)
    return when.replace(tzinfo=UTC) - dt.timedelta(hours=central_offset(guess))


def parse_until(text):
    """A return date to UTC. A date alone is the START of that day (Central): the task is open again from then."""
    if not text:
        return None
    text = text.strip()
    if re.fullmatch(r"\d{4}-\d\d-\d\d", text):
        text += "T00:00:00"
    return parse_due(text)


def age_text(seconds):
    seconds = max(0, int(seconds))
    if seconds < 3600:
        return "%d min" % (seconds // 60)
    if seconds < 2 * 86400:
        return "%d h" % (seconds // 3600)
    return "%d days" % (seconds // 86400)


# ------------------------------------------------------------------------------------------------------------------ text

def redact(text):
    text = SECRETS.sub("[secret removed]", text)

    def long_token(m):
        word = m.group(0)
        if re.fullmatch(r"[0-9a-fA-F]+", word) or not (re.search(r"\d", word) and re.search(r"[A-Za-z]", word)):
            return word                                           # a commit hash, or plain words joined by dashes
        return "[token removed]"
    return LONG_TOKEN.sub(long_token, text)


def squash(text):
    return " ".join(str(text or "").split())


def clip(text, cap):
    text = squash(text)
    return text if len(text) <= cap else text[:max(0, cap - 3)] + "..."


def ascii_json(obj):
    return json.dumps(obj, ensure_ascii=True, separators=(",", ":"), sort_keys=False)


def digest(text):
    return hashlib.sha1(squash(text).encode("utf-8", "replace")).hexdigest()[:16]


# --------------------------------------------------------------------------------------------------------- the file lock

class LockTimeout(OSError):
    """The lock is held by another process for longer than we may wait."""


class Lock:
    """An exclusive lock on <data>/ledger.lock for all processes (msvcrt on Windows, flock elsewhere)."""

    def __init__(self, folder, wait=60.0):
        self.path = os.path.join(folder, "ledger.lock")
        self.wait = wait
        self.fd = None

    def __enter__(self):
        os.makedirs(os.path.dirname(self.path), exist_ok=True)
        self.fd = open(self.path, "a+b")
        end = time.monotonic() + self.wait
        while True:
            try:
                if os.name == "nt":
                    import msvcrt
                    self.fd.seek(0)
                    msvcrt.locking(self.fd.fileno(), msvcrt.LK_NBLCK, 1)
                else:
                    import fcntl
                    fcntl.flock(self.fd.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
                return self
            except OSError:
                if time.monotonic() > end:
                    self.fd.close()
                    raise LockTimeout("the ledger is locked by another process (waited %.0f s)" % self.wait)
                time.sleep(0.02)

    def __exit__(self, *exc):
        try:
            if os.name == "nt":
                import msvcrt
                self.fd.seek(0)
                msvcrt.locking(self.fd.fileno(), msvcrt.LK_UNLCK, 1)
            else:
                import fcntl
                fcntl.flock(self.fd.fileno(), fcntl.LOCK_UN)
        finally:
            self.fd.close()


def atomic_write(path, data):
    """Write bytes to path through a temporary file in the same folder; fsynced, then renamed over it."""
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    tmp = "%s.tmp%d" % (path, os.getpid())
    with open(tmp, "wb") as fh:
        fh.write(data)
        fh.flush()
        os.fsync(fh.fileno())
    os.replace(tmp, path)


# ------------------------------------------------------------------------------------------------------------ the replay

class State:
    """The ledger replayed: messages, tasks, agents, and what has been seen."""

    def __init__(self):
        self.msgs = {}
        self.tasks = {}
        self.agents = {}                    # id -> {"start": event, "end": event or None}
        self.seen = set()                   # (session, uuid or "L<line>") of every msg
        self.copies = {}                    # (time, digest of the text or of the images) -> sessions that hold it: a copy in ANOTHER chat
        self.compacts = {}                  # (session, uuid) -> the compaction event
        self.last_m = 0
        self.last_t = 0
        self.n_events = 0
        self.bad_lines = []                 # line numbers in the ledger that are not events (set by replay)
        self.locked_out = False             # safe_replay could not take the lock to repair: the state is as it is on disk

    def apply(self, ev):
        self.n_events += 1
        kind = ev.get("ev")
        if kind == "msg":
            self.msgs[ev["id"]] = dict(ev, verdict=None, history=[], tasks=[], parts=0)
            self.seen.add((ev.get("session"), ev.get("uuid") or "L%s" % ev.get("line")))
            for key in copy_keys(ev):
                self.copies.setdefault(key, set()).add(ev.get("session"))
            self.last_m = max(self.last_m, _num(ev["id"]))
        elif kind == "verdict":
            for mid in ev.get("ids", []):
                msg = self.msgs.get(mid)
                if msg is not None:
                    row = {k: ev.get(k) for k in ("kind", "value", "note", "of", "check", "at", "quote", "parts", "replaces",
                                                  "fault", "missed_by")}
                    msg["history"].append(row)
                    msg["verdict"] = row
                    if ev.get("kind") == "task":
                        for tid in re.findall(r"T\d+", ev.get("value") or ""):
                            if tid not in msg["tasks"]:
                                msg["tasks"].append(tid)
                    msg["parts"] = max(msg["parts"], int(ev.get("parts") or 0))
        elif kind == "task":
            task = {"id": ev["id"], "title": ev.get("title", ""), "p": ev.get("p", 2), "owner": ev.get("owner", ""),
                    "due": ev.get("due"), "next": ev.get("next", ""), "from": list(ev.get("from", [])),
                    "state": known_state(ev.get("state", "open")), "created": ev.get("at"), "touched": ev.get("at"),
                    "notes": [], "proof": None, "closed_at": None, "reason": None,
                    "kind": ev.get("kind") or "task", "program": bool(ev.get("program")), "after": list(ev.get("after", [])),
                    "every": ev.get("every"), "parkings": 0, "until": None, "waits": None}
            self.tasks[ev["id"]] = task
            self.last_t = max(self.last_t, _num(ev["id"]))
        elif kind == "update":
            task = self.tasks.get(ev["id"])
            if task is not None:
                fields = ev.get("fields") or {}
                if fields.get("state") not in (None, "parked"):
                    task["until"] = task["waits"] = None
                if fields.get("state") == "parked":
                    task["parkings"] += 1
                for key, value in fields.items():
                    task[key] = known_state(value) if key == "state" else value
                if ev.get("note"):
                    task["notes"].append({"at": ev.get("at"), "text": ev["note"]})
                task["touched"] = ev.get("at")
        elif kind == "close":
            task = self.tasks.get(ev["id"])
            if task is not None:
                task.update(state="done", proof=ev.get("proof"), proof_check=ev.get("check"), closed_at=ev.get("at"),
                            touched=ev.get("at"))
        elif kind == "drop":
            task = self.tasks.get(ev["id"])
            if task is not None:
                task.update(state="dropped", reason=ev.get("reason"), closed_at=ev.get("at"), touched=ev.get("at"))
        elif kind == "compact":
            self.compacts[(ev.get("session"), ev.get("uuid"))] = ev
        elif kind == "agent":
            row = self.agents.setdefault(ev["id"], {"start": None, "end": None})
            if ev.get("op") == "start":
                row["start"] = ev
                row["end"] = None
            elif ev.get("op") == "end":
                row["end"] = ev


def copy_keys(ev):
    """The keys under which a message is known as a possible copy: (time, digest of what it holds). A row written before the
    milliseconds were kept has only seconds, and a digest of the first 300 characters: both stay readable."""
    stamp = ev.get("ms") or ev.get("at")
    text = ev.get("text") or ""
    keys = []
    if ev.get("imgd"):
        keys.append((stamp, "img:" + ev["imgd"]))
    if text:
        keys.append((stamp, digest(text)))
        if not ev.get("ms"):
            keys.append((stamp, digest(text[:300])))
    return keys


def _num(ident):
    m = re.search(r"\d+", ident or "")
    return int(m.group(0)) if m else 0


def parse_ledger_bytes(data):
    """(events, problems) of a ledger's bytes. A line that is not a JSON object is a problem (with its line number)."""
    events, problems = [], []
    for number, raw in enumerate(data.split(b"\n"), 1):
        if not raw.strip():
            continue
        try:
            ev = json.loads(raw)
            if not isinstance(ev, dict) or "ev" not in ev:
                raise ValueError("not an event")
        except ValueError:
            problems.append(number)
            continue
        events.append(ev)
    return events, problems


def replay(path=None):
    path = path or ledger_path()
    state = State()
    try:
        with open(path, "rb") as fh:
            data = fh.read()
    except FileNotFoundError:
        return state
    events, bad = parse_ledger_bytes(data)
    state.bad_lines = bad
    for ev in events:
        state.apply(ev)
    return state


class Ledger:
    """A locked session on the ledger: `state` is the replay at lock time, `append` writes events and applies them to it."""

    def __init__(self, wait=60.0):
        self.lock = Lock(data_dir(), wait)
        self.state = None

    def __enter__(self):
        self.lock.__enter__()
        try:
            ensure_ledger()
            open(ledger_path(), "ab").close()                    # from now on a missing ledger is damage, not a first run
            self.state = replay()
        except BaseException:
            self.lock.__exit__(None, None, None)
            raise
        return self

    def __exit__(self, *exc):
        self.lock.__exit__(*exc)

    def append(self, events):
        if not events:
            return
        stamp = iso(now_utc())
        lines = []
        for ev in events:
            ev.setdefault("at", stamp)
            lines.append(ascii_json(ev))
        payload = ("\n".join(lines) + "\n").encode("ascii")
        path = ledger_path()
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "ab") as fh:
            if fh.tell() > 0:                                    # a crash can leave a last line with no LF: keep it apart
                with open(path, "rb") as rd:
                    rd.seek(-1, os.SEEK_END)
                    if rd.read(1) != b"\n":
                        fh.write(b"\n")
            fh.write(payload)
            fh.flush()
            os.fsync(fh.fileno())
        for ev in events:
            self.state.apply(ev)


# ------------------------------------------------------------------------------------------------------ message shapes

def blocks_of(content):
    if isinstance(content, str):
        return [{"type": "text", "text": content}]
    return [b for b in content or [] if isinstance(b, dict)]


def human_text(content):
    """(text, image count) of the part of a typed message that is his: machine blocks (the browser extension's, the IDE's,
    reminders) are dropped. ('', 0) when nothing of his is left."""
    parts, images = [], 0
    for block in blocks_of(content):
        kind = block.get("type")
        if kind == "image":
            images += 1
        elif kind == "text":
            text = block.get("text") or ""
            if COMMAND_LEAD.match(text):                          # /plan fix the parser: the name and the arguments; a bare /clear is not text
                name, args = COMMAND_NAME.search(text), COMMAND_ARGS.search(text)
                args = squash(args.group(1)) if args else ""
                if args:
                    parts.append(("%s %s" % (name.group(1) if name else "", args)).strip())
                continue
            text = INLINE_MACHINE.sub(" ", text)
            if not text.strip() or MACHINE_LEAD.match(text):
                continue
            parts.append(text)
    text = squash(" ".join(parts))
    if text.startswith(MACHINE_TEXT) or "NOT USER INPUT" in text[:200]:
        return "", 0
    return text, images


def is_human_user_row(row):
    if row.get("type") != "user" or row.get("isMeta") or row.get("isCompactSummary") or row.get("isSidechain"):
        return False
    origin = row.get("origin") if isinstance(row.get("origin"), dict) else {}
    if origin.get("kind") != "human" and row.get("turnOrigin") != "human":
        return False
    return not any(b.get("type") == "tool_result" for b in blocks_of((row.get("message") or {}).get("content")))


def row_time(row):
    stamp = row.get("timestamp")
    when = parse_iso(stamp) if isinstance(stamp, str) else None
    return iso(when) if when else None


def row_time_ms(row):
    stamp = row.get("timestamp")
    when = parse_iso(stamp) if isinstance(stamp, str) else None
    return when.strftime("%Y-%m-%dT%H:%M:%S.") + "%03dZ" % (when.microsecond // 1000) if when else None


def image_digest(content):
    """A digest of the pictures of a typed message ('' when it has none): a picture-only message has no text to compare."""
    data = [json.dumps(b.get("source"), sort_keys=True, default=str) for b in blocks_of(content) if b.get("type") == "image"]
    return hashlib.sha1("|".join(data).encode("utf-8", "replace")).hexdigest()[:16] if data else ""


class FileScan:
    """The reading of one transcript from a byte offset. It holds what must survive between runs (timers, open tool calls)."""

    MARKS = (b'"human"', b"queue-operation", b'"Agent"', b"run_in_background", b"<task-id>", b"agentId", b"backgroundTaskId",
             b"CronCreate", b"ScheduleWakeup", b"popAll", b"compact_boundary")

    def __init__(self, session, saved=None):
        saved = saved or {}
        self.session = session
        self.timers = set(saved.get("timers", []))
        self.pending = dict(saved.get("pending", {}))
        self.msgs = []                        # candidate messages, in file order
        self.events = []                      # agent events
        self.loose = []                       # queue removals that no delivery explains (undelivered)
        self.humans = set()                   # digests of the typed texts of this pass
        self.compacts = []                    # compact_boundary rows: the chat was compacted here

    def save(self):
        keep = sorted(self.pending.items(), key=lambda kv: kv[1].get("at", ""))[-200:]
        return {"timers": sorted(self.timers)[-200:], "pending": dict(keep)}

    def feed(self, raw, line):
        if not any(mark in raw for mark in self.MARKS):
            return
        try:
            row = json.loads(raw)
        except ValueError:
            return
        if not isinstance(row, dict) or row.get("isSidechain"):
            return
        kind = row.get("type")
        if kind == "assistant":
            self._assistant(row)
        elif kind == "user":
            self._user(row, line)
        elif kind == "attachment":
            self._attachment(row, line)
        elif kind == "queue-operation":
            self._queue(row, line)
        elif kind == "system" and row.get("subtype") == "compact_boundary":
            self.compacts.append({"at": row_time(row) or "", "uuid": row.get("uuid") or "L%d" % line})

    def _assistant(self, row):
        at = row_time(row) or ""
        for block in blocks_of((row.get("message") or {}).get("content")):
            if block.get("type") != "tool_use":
                continue
            name, inp = block.get("name"), block.get("input") if isinstance(block.get("input"), dict) else {}
            if name in ("CronCreate", "ScheduleWakeup"):
                self.timers.add(digest(inp.get("prompt")))
            elif name == "Agent" or (name in ("Bash", "PowerShell") and inp.get("run_in_background")):
                what = inp.get("description") or inp.get("command") or ""
                self.pending[block.get("id")] = {"kind": "agent" if name == "Agent" else "bash", "at": at,
                                                 "description": clip(redact(str(what)), 120), "model": inp.get("model"),
                                                 "subagent_type": inp.get("subagent_type")}

    def _user(self, row, line):
        message = row.get("message") or {}
        content = message.get("content")
        origin = row.get("origin") if isinstance(row.get("origin"), dict) else {}
        # origin human is checked FIRST: a typed message that mentions <task-id> is his, not a notice. A notice may carry list content.
        if origin.get("kind") != "human":
            as_text = content if isinstance(content, str) else " ".join(b.get("text") or "" for b in blocks_of(content)
                                                                        if b.get("type") == "text")
            if origin.get("kind") == "task-notification" or "<task-id>" in as_text[:400]:
                self._notification(as_text)
                return
        result = row.get("toolUseResult")
        if isinstance(result, dict) and ("agentId" in result or "backgroundTaskId" in result):
            self._launched(row, result, content)
            return
        if is_human_user_row(row):
            self._human(row, line, content, "user")

    def _attachment(self, row, line):
        att = row.get("attachment")
        if not isinstance(att, dict) or att.get("type") != "queued_command":
            return
        origin = att.get("origin") if isinstance(att.get("origin"), dict) else {}
        prompt = att.get("prompt")
        if origin.get("kind") == "task-notification":
            self._notification(prompt if isinstance(prompt, str) else " ".join(b.get("text", "") for b in blocks_of(prompt)))
        elif origin.get("kind") == "human":
            self._human(row, line, prompt, "queued")

    def _human(self, row, line, content, src):
        text, images = human_text(content)
        if not text and not images:
            return
        if text and digest(text) in self.timers:
            return                                               # a timer's prompt, not a person
        self.humans.add(digest(redact(text)))                    # new_events compares the redacted text
        self.msgs.append({"line": line, "uuid": row.get("uuid") or "", "at": row_time(row) or "", "ms": row_time_ms(row) or "",
                          "text": text, "images": images, "imgd": image_digest(content) if images else "", "src": src})

    def _queue(self, row, line):
        op, reason = row.get("operation"), row.get("reason")
        content = row.get("content")
        if op not in ("remove", "popAll") or not isinstance(content, str) or not content.strip():
            return
        if reason in ("absorbed_mid_turn", "delivered_to_agent"):
            return                                               # delivered: the attachment is the message
        text, images = human_text(content)
        if text and not MACHINE_LEAD.match(content):
            self.loose.append({"line": line, "uuid": row.get("commandUuid") or "", "at": row_time(row) or "", "text": text,
                               "images": images, "src": "queue-%s" % op, "undelivered": True})

    def _launched(self, row, result, content):
        at = row_time(row) or ""
        use_id = None
        for block in blocks_of(content):
            if block.get("type") == "tool_result":
                use_id = block.get("tool_use_id")
        use = self.pending.pop(use_id, None) or {}
        if "agentId" in result and (result.get("status") == "async_launched" or result.get("isAsync")):
            ident, kind = str(result["agentId"]), "agent"
        elif "backgroundTaskId" in result:
            ident, kind = str(result["backgroundTaskId"]), "bash"
        else:
            return
        self.events.append({"ev": "agent", "op": "start", "id": ident, "kind": kind, "session": self.session, "at": at or None,
                            "description": clip(redact(str(use.get("description") or result.get("description") or "")), 120),
                            "model": use.get("model") or result.get("resolvedModel"),
                            "subagent_type": use.get("subagent_type")})

    def _notification(self, text):
        if not isinstance(text, str):
            return
        ident = re.search(r"<task-id>([\w-]+)</task-id>", text)
        status = re.search(r"<status>([\w-]+)</status>", text)
        if ident and status and status.group(1) in ("completed", "failed", "stopped", "killed", "cancelled", "error"):
            self.events.append({"ev": "agent", "op": "end", "id": ident.group(1), "session": self.session,
                                "status": status.group(1)})


# ------------------------------------------------------------------------------------------------------------------ adapters

# One table of transcript readers: (name, a function that lists the transcript files of this project, the class that reads a
# file line by line and returns his typed messages). Claude Code is the first. Looked at on this machine (read-only, 2026-12-18):
# Codex keeps sessions in ~/.codex/sessions, and every one of them for this folder is a `codex exec` run or a subagent (a
# prompt that one of OUR tools sent, never typed by him); Gemini's chats are the a2a server's and the Antigravity brain has no
# folder link; Kimi and Grok keep one folder per tool run (review, census, triage). No local transcript with his own typed
# messages exists for them, so no adapter is added (a wrong one would count our prompts as his). `note` puts a message in by hand.
ADAPTERS = [
    {"name": "claude", "files": transcript_files, "scanner": FileScan},
]


def adapter_files():
    """[(adapter, path)] for every transcript of every adapter."""
    out = []
    for adapter in ADAPTERS:
        out.extend((adapter, path) for path in adapter["files"]())
    return out


# ------------------------------------------------------------------------------------------------------------------ sync

def load_sync_state():
    try:
        with open(state_path(), "rb") as fh:
            data = json.loads(fh.read())
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def save_sync_state(data):
    atomic_write(state_path(), json.dumps(data, indent=1, sort_keys=True).encode("utf-8"))


HEAD_BYTES = 4096


def head_digest(path, length):
    """A digest of the first `length` bytes of a file (None when it cannot be read or is shorter): a transcript that was rewritten
    keeps its size by chance, but not its first kilobytes."""
    try:
        with open(path, "rb") as fh:
            data = fh.read(length)
    except OSError:
        return None
    return hashlib.sha1(data).hexdigest()[:16] if len(data) == length else None


def head_changed(path, saved):
    """True when the start of the file is no longer what it was when the offset was saved. A state saved before this check
    (no `head`) is trusted once, and given its head by the next write."""
    if not saved.get("head") or not saved.get("head_len"):
        return False
    return head_digest(path, int(saved["head_len"])) != saved["head"]


def head_state(path, offset):
    length = min(HEAD_BYTES, offset)
    return {"head": head_digest(path, length) or "", "head_len": length} if length else {"head": "", "head_len": 0}


def scan_file(path, saved, deadline=None, scanner=None):
    """Read the new complete lines of one transcript. Returns (FileScan, new offset, new line number, finished)."""
    scanner = scanner or FileScan
    session = os.path.basename(path)[:-6]
    scan = scanner(session, saved.get("scan"))
    offset, line = int(saved.get("offset", 0)), int(saved.get("line", 0))
    size = os.path.getsize(path)
    if size < offset or (offset and head_changed(path, saved)):     # shrank or rewritten: a new file, read again from the start
        offset, line, scan = 0, 0, scanner(session)
    finished = True
    with open(path, "rb") as fh:
        fh.seek(offset)
        for raw in fh:
            if not raw.endswith(b"\n"):
                break                                    # half written: the next run takes it
            offset += len(raw)
            line += 1
            scan.feed(raw, line)
            if deadline is not None and line % 500 == 0 and time.monotonic() > deadline:
                finished = False
                break
    return scan, offset, line, finished


def sync(session=None, extra=None, budget=None, verbose=None, lock_wait=60.0):
    """Read the new bytes of the transcripts and write each new message of his as an M row. Returns a summary dict.
    The lock is taken for ONE file at a time (another writer is never kept out for the whole scan). `lock_wait` is how long one
    wait for the lock may last; the `budget` starts when the first lock is held, so a long wait cannot eat it. A wait that runs
    out, or a budget that runs out, ends the sync as `partial` (and `locked` says which)."""
    started = time.monotonic()
    pairs = adapter_files()
    scanners = {os.path.abspath(path): adapter["scanner"] for adapter, path in pairs}
    files = [path for _, path in pairs]
    known = {os.path.normcase(os.path.abspath(f)) for f in files}
    for path in extra or []:
        path = os.path.abspath(path)
        if in_project(path) and os.path.exists(path) and os.path.normcase(path) not in known:       # Windows paths ignore case
            known.add(os.path.normcase(path))
            files.append(path)
            scanners[path] = FileScan
    if session:
        files = [f for f in files if os.path.basename(f)[:-6] == session]
    summary = {"files": len(files), "changed": 0, "new": 0, "agents": 0, "partial": False, "locked": False, "first": None,
               "last": None, "missing": 0}
    if budget:                          # a hook: the current chat first, then the newest (its budget may run out)
        files.sort(key=lambda f: (os.path.basename(f)[:-6] != session, -os.path.getmtime(f)))
    else:                               # no budget: oldest first, so that the M numbers follow the time
        files.sort(key=os.path.getmtime)
    deadline = None
    for path in files:
        if deadline is not None and time.monotonic() > deadline:
            summary["partial"] = True
            break
        wait = lock_wait
        if deadline is not None:                                  # a later wait may not carry a hook past its own limit
            wait = min(lock_wait, max(0.05, deadline - time.monotonic()))
        try:
            led = Ledger(wait=wait).__enter__()
        except LockTimeout:
            summary["partial"] = summary["locked"] = True
            break
        try:
            if deadline is None and budget:
                deadline = time.monotonic() + budget              # the budget starts AFTER the lock
            saved_all = load_sync_state()
            files_state = saved_all.setdefault("files", {})
            key = os.path.abspath(path).replace("\\", "/")
            saved = files_state.get(key) or {}
            try:
                size = os.path.getsize(path)
            except OSError:
                continue
            if saved.get("offset") == size and saved.get("size") == saved.get("offset") and not head_changed(path, saved):
                continue
            scan, offset, line, finished = scan_file(path, saved, deadline, scanners.get(os.path.abspath(path)))
            events = new_events(led.state, scan, os.path.basename(path)[:-6], os.path.basename(path))
            if events:
                led.append(events)
                summary["new"] += sum(1 for e in events if e["ev"] == "msg")
                summary["agents"] += sum(1 for e in events if e["ev"] == "agent")
                ids = [e["id"] for e in events if e["ev"] == "msg"]
                if ids:
                    summary["first"] = summary["first"] or ids[0]
                    summary["last"] = ids[-1]
            if offset != saved.get("offset") or events:
                summary["changed"] += 1
            files_state[key] = dict({"offset": offset, "line": line, "size": os.path.getsize(path), "scan": scan.save()},
                                    **head_state(path, offset))
            if not finished:
                summary["partial"] = True
            save_sync_state(saved_all)
            if events and (summary["new"] or summary["agents"]):
                after_write(led.state, "sync")
            if not finished:
                break
        finally:
            led.__exit__(None, None, None)
    if not summary["partial"]:                                    # a partial sync did not read everything: it is no "last sync"
        try:
            with Ledger(wait=min(lock_wait, 5.0)) as led:
                saved_all = load_sync_state()
                saved_all["last_sync"] = iso(now_utc())
                save_sync_state(saved_all)
                summary["missing"] = sum(1 for m in led.state.msgs.values() if not m["verdict"])
        except LockTimeout:
            summary["partial"] = summary["locked"] = True
    if summary["partial"]:
        summary["missing"] = sum(1 for m in safe_replay().msgs.values() if not m["verdict"])
    summary["secs"] = round(time.monotonic() - started, 2)
    return summary


def new_events(state, scan, session, filename):
    """The ledger events of one scan: new messages (numbered in file order) and agent events not yet recorded."""
    events = []
    number = state.last_m
    pending_keys = set()
    pending_copies = {}
    for cand in scan.msgs:
        key = (session, cand["uuid"] or "L%d" % cand["line"])
        if key in state.seen or key in pending_keys:
            continue                                   # the same chat: the uuid (or the line) decides, never the text
        text = clip(redact(cand["text"]), TEXT_CAP)
        ev = {"ev": "msg", "id": "M%d" % (number + 1), "session": session, "line": cand["line"], "uuid": cand["uuid"],
              "at": cand["at"], "ms": cand.get("ms") or "", "text": text, "len": len(redact(cand["text"])),
              "images": cand["images"], "src": cand["src"], "file": filename}
        if cand.get("imgd"):
            ev["imgd"] = cand["imgd"]
        keys = copy_keys(ev)
        if cand.get("ms"):                             # a row written before the milliseconds were kept is found by its second
            keys += [(cand["at"], k[1]) for k in copy_keys(dict(ev, ms=""))]
        if any((state.copies.get(k, set()) | pending_copies.get(k, set())) - {session} for k in keys):
            continue                                   # another chat holds the same words (or pictures) at the same millisecond
        for k in keys:
            pending_copies.setdefault(k, set()).add(session)
        pending_keys.add(key)
        number += 1
        events.append(ev)
    known = {digest(m["text"][:300]) for m in state.msgs.values() if m.get("session") == session}
    for cand in scan.loose:
        key = (session, cand["uuid"] or "L%d" % cand["line"])
        text = redact(cand["text"])
        if key in state.seen or key in pending_keys or digest(text) in scan.humans or digest(text[:300]) in known:
            continue
        pending_keys.add(key)
        number += 1
        events.append({"ev": "msg", "id": "M%d" % number, "session": session, "line": cand["line"], "uuid": cand["uuid"],
                       "at": cand["at"], "text": clip(text, TEXT_CAP), "len": len(text), "images": cand["images"],
                       "src": cand["src"], "file": filename, "undelivered": True})
    for c in scan.compacts:
        if (session, c["uuid"]) not in state.compacts:
            events.append({"ev": "compact", "session": session, "uuid": c["uuid"], "at": c["at"] or iso(now_utc())})
    for ev in scan.events:
        row = state.agents.get(ev["id"]) or {}
        if ev["op"] == "start" and row.get("start"):
            continue
        if ev["op"] == "end" and row.get("end") and row["end"].get("status") == ev.get("status"):
            continue
        if ev["op"] == "end" and not ev.get("at"):
            ev = dict(ev, at=iso(now_utc()))
        events.append(ev)
    return events


def after_write(state, why):
    """What follows each write, with the lock held: the backup and the view (AFTER_WRITE, filled below)."""
    for fn in AFTER_WRITE:
        fn(state, why)


AFTER_WRITE = []


# -------------------------------------------------------------------------------------------------------------- proofs

VERSION_RE = re.compile(r"v?(\d+\.\d+\.\d+)")


def git(args, cwd=None, timeout=30):
    try:
        done = subprocess.run(["git"] + args, cwd=cwd or repo_root(), capture_output=True, encoding="utf-8", errors="replace",
                              timeout=timeout, stdin=subprocess.DEVNULL, creationflags=NO_WINDOW)
        return done.returncode, done.stdout.strip(), done.stderr.strip()
    except (OSError, subprocess.SubprocessError) as exc:
        return None, "", str(exc)


def check_proof(proof):
    """Resolve a proof. Returns (ok, how, reason): how says how it was checked; reason says why a proof was refused."""
    proof = (proof or "").strip()
    if not proof:
        return False, "", "no proof given"
    m = VERSION_RE.fullmatch(proof)
    if m:
        version = m.group(1)
        try:
            with open(os.path.join(repo_root(), "CHANGELOG.md"), encoding="utf-8", errors="replace") as fh:
                for row in fh:
                    if row.startswith("##") and re.search(r"\bv?%s\b" % re.escape(version), row):
                        return True, "CHANGELOG.md heads a section of v%s" % version, ""
        except OSError as exc:
            return False, "", "CHANGELOG.md cannot be read (%s)" % exc
        return False, "", "no section of CHANGELOG.md is headed v%s" % version
    m = re.fullmatch(r"issue\s*#(\d+)", proof, re.I)
    if m:
        return True, "issue #%s accepted as typed, NOT checked" % m.group(1), ""
    m = re.fullmatch(r"game:\s*[\"'](.{3,})[\"']", proof, re.S)
    if m:
        return True, "game line quoted, NOT checked by a machine", ""
    if re.fullmatch(r"[0-9a-fA-F]{7,40}", proof) and not os.path.exists(proof):
        code, _, err = git(["merge-base", "--is-ancestor", proof, "origin/main"])
        if code == 0:
            return True, "commit %s is on origin/main" % proof[:12], ""
        if code == 1:
            return False, "", "commit %s is not on origin/main" % proof[:12]
        return False, "", "git cannot resolve %s against origin/main (%s)" % (proof[:12], err[:80] or "no answer")
    for candidate in (proof, os.path.join(repo_root(), proof)):
        if os.path.isfile(candidate):                      # a folder ("." or "tools") is no proof
            return True, "the file exists: %s" % proof, ""
    return False, "", ("the proof %r is no commit on origin/main, no vX.Y.Z of CHANGELOG.md, no existing file, no issue #N "
                       "and no game: \"<line>\"" % proof[:60])


# --------------------------------------------------------------------------------------------------------------- commands

class Refusal(Exception):
    """A refusal: printed on one line, exit 1."""


def expand_ids(tokens, state):
    """'M1', 'M2-M9', 'M3-5' and comma lists to a list of ids that exist."""
    ids = []
    for token in tokens:
        for part in token.split(","):
            part = part.strip()
            if not part:
                continue
            m = re.fullmatch(r"M(\d+)(?:-M?(\d+))?", part, re.I)
            if not m:
                raise Refusal("%r is not a message id (M12, M2-M9)" % part)
            low, high = int(m.group(1)), int(m.group(2) or m.group(1))
            if high < low:
                raise Refusal("the range %s runs backwards" % part)
            if high - low > 5000:
                raise Refusal("the range %s is too wide" % part)
            for n in range(low, high + 1):
                mid = "M%d" % n
                if mid not in state.msgs:
                    raise Refusal("%s does not exist" % mid)
                if mid not in ids:
                    ids.append(mid)
    return ids


def split_verdict(words):
    ids = []
    while words and re.fullmatch(r"M\d+(?:-M?\d+)?(?:,M\d+(?:-M?\d+)?)*", words[0], re.I):
        ids.append(words.pop(0))
    return ids, words


def rule_file_exists(value):
    memory = os.path.dirname(view_path())
    for candidate in (value, os.path.join(repo_root(), value), os.path.join(memory, value)):
        if os.path.isfile(candidate):
            return True
    return False


def quote_in_ledger(state, quote):
    """True when the words of the quote occur, in that order, in one of HIS messages in the ledger."""
    wanted = squash(quote).lower()
    if len(wanted) < 10 or len(wanted.split()) < 2:
        return False
    return any(wanted in squash(m["text"]).lower() for m in state.msgs.values())


def build_verdict(state, words, note="", of=None, quote=None, parts=None, tasks=None, replaces=None, fault=False, missed_by=None):
    ids_tokens, rest = split_verdict(list(words))
    if not ids_tokens:
        raise Refusal("verdict: give message ids first (M12 M13-M15)")
    ids = expand_ids(ids_tokens, state)
    if not rest or rest[0] not in VERDICT_KINDS:
        raise Refusal("verdict: the kind is one of %s" % ", ".join(VERDICT_KINDS))
    kind, value = rest[0], " ".join(rest[1:]).strip()
    ev = {"ev": "verdict", "ids": ids, "kind": kind, "value": value or None, "note": clip(redact(note or ""), 300) or None,
          "of": None, "check": None}
    if parts is not None:
        try:
            parts = int(parts)
        except (TypeError, ValueError):
            raise Refusal("verdict: --parts is a number")
        if not 1 <= parts <= 50:
            raise Refusal("verdict: --parts is a number from 1 to 50")
        ev["parts"] = parts
    if fault or missed_by:
        if not (fault and squash(missed_by or "")):
            raise Refusal("verdict: --fault goes with --missed-by <the check that should have caught it>, and the other way round")
        ev["fault"] = True
        ev["missed_by"] = clip(redact(missed_by), 120)
    if kind == "task":
        listed = split_ids(value) + [t.upper() for t in (tasks or [])]
        listed = list(dict.fromkeys(listed))
        if not listed or any(not re.fullmatch(r"T\d+", t) or t not in state.tasks for t in listed):
            raise Refusal("verdict task: %r is no task (add it first: add \"<title>\" --next \"...\" --from %s)" % (
                ", ".join(listed) or value, ids[0]))
        ev["value"] = ",".join(listed)
        ev["parts"] = max(ev.get("parts") or 0, len(listed))
    elif tasks:
        raise Refusal("--task is only for the kind task")
    elif kind == "done":
        ok, how, why = check_proof(value)
        if not ok:
            raise Refusal("verdict done: the proof does not resolve: %s" % why)
        ev["check"] = how
    elif kind == "rule":
        if not value or not rule_file_exists(value):
            raise Refusal("verdict rule: the file %r does not exist (a memory file or a document)" % value)
        if not squash(replaces or ""):
            raise Refusal("verdict rule: --replaces <the rule it replaces, or none> is required: a new rule is checked against the old")
        ev["replaces"] = clip(redact(replaces), 120)
    elif kind == "dropped":
        if len(value) < 3:
            raise Refusal("verdict dropped: a reason is required")
        if not quote_in_ledger(state, quote or ""):
            raise Refusal("verdict dropped: --quote must hold words (two or more, 10 characters or more) that really occur in one "
                          "of his messages in the ledger: a drop that quotes nothing is a drop that read nothing")
        ev["value"] = clip(redact(value), 300)
        ev["quote"] = clip(redact(quote), 200)
    elif kind == "context":
        if not of:
            raise Refusal("verdict context: --of M<n> is required (the message that this one belongs to)")
        of = expand_ids([of], state)
        if len(of) != 1:
            raise Refusal("verdict context: --of names one message")
        if of[0] in ids:
            raise Refusal("verdict context: a message cannot belong to itself")
        ev["of"] = of[0]
    elif kind == "answered":
        ok, how, why = check_kind_proof("question", value)           # answer: <10+ characters> or any task proof
        if not ok:
            raise Refusal("verdict answered: give `answer: <what was answered, 10 characters or more>` or a proof (%s)" % why)
        ev["check"] = how
        ev["value"] = clip(redact(value), 300)
    if kind not in ("context",) and of:
        raise Refusal("--of is only for the kind context")
    if replaces and kind != "rule":
        raise Refusal("--replaces is only for the kind rule")
    if quote and kind != "dropped":
        raise Refusal("--quote is only for the kind dropped")
    return ev


def build_note(state, text, now=None):
    """A message put in by hand (any person or model): a row with source note."""
    text = redact(squash(text))
    if len(text) < 3:
        raise Refusal("note: the text is required")
    now = now or now_utc()
    stamp = iso(now)
    ident = "note-%s-%s" % (stamp.replace(":", ""), digest(text)[:8])
    if ("note", ident) in state.seen:
        raise Refusal("note: the same note was already put in this second")
    return {"ev": "msg", "id": "M%d" % (state.last_m + 1), "session": "note", "line": 0, "uuid": ident, "at": stamp,
            "text": clip(text, TEXT_CAP), "len": len(text), "images": 0, "src": "note", "file": "note"}


def back_from_parking(task, now):
    """A parked task whose return date has come is open again, by itself: this is computed, no job runs."""
    until = parse_until(task.get("until")) if task.get("state") == "parked" else None
    return bool(until and until <= now)


def is_parked(task, now):
    return task.get("state") == "parked" and not back_from_parking(task, now)


def is_open_work(task, now):
    """What counts as open: a task (not a question or a rule) that is not done, dropped or parked until later."""
    if task.get("kind", "task") != "task":
        return False
    return task["state"] in ("open", "running", "waiting-owner", "waiting-other") or back_from_parking(task, now)


def untouched_days(task, now):
    touched = parse_iso(task.get("touched")) or now
    return max(0, int((now - touched).total_seconds() // 86400))


def count_requests(text):
    """How many requests one message seems to hold: its numbered items (1. 2. 3.) or its question marks, the larger. Text he pasted
    (a game log, another chat) is not his asking: its question marks are not counted."""
    text = re.sub(r"<pasted_content\b[^<>]*>.*?(?:</pasted_content[^>]*>|\Z)", " ", text or "", flags=re.S)
    numbers = [int(n) for n in re.findall(r"(?:^|\s)\(?(\d{1,2})[.)]\s+\S", text or "")]
    items = 0
    for number in numbers:
        if number == items + 1:
            items += 1
    return max(items, (text or "").count("?"))


def covered_parts(msg):
    return max(msg.get("parts") or 0, len(msg.get("tasks") or []), 1 if msg.get("verdict") else 0)


def parts_warning(state, ids):
    out = []
    for mid in ids:
        msg = state.msgs.get(mid)
        if not msg or not msg.get("verdict"):
            continue
        wanted = count_requests(msg["text"])
        if wanted > covered_parts(msg):
            out.append("WARNING: %s holds about %d requests (a numbered list or several question marks) and its verdict covers %d "
                       "part%s: add a task for each (add ... --from %s) or give --parts %d" % (
                           mid, wanted, covered_parts(msg), "" if covered_parts(msg) == 1 else "s", mid, wanted))
    return out


def split_ids(text):
    return [part.strip().upper() for part in re.split(r"[,\s]+", text or "") if part.strip()]


def parse_decisions(state, keep, finish, park, now):
    """{task id: ("keep",) | ("finish",) | ("park", until)} from the three option strings. Each id must be a live task."""
    decided = {}

    def put(tid, what):
        if tid not in state.tasks or state.tasks[tid]["state"] in ("done", "dropped"):
            raise Refusal("decision: %s is not an open task" % tid)
        if tid in decided:
            raise Refusal("decision: %s has two decisions" % tid)
        decided[tid] = what
    for tid in split_ids(keep):
        put(tid, ("keep",))
    for tid in split_ids(finish):
        put(tid, ("finish",))
    for part in [x for x in re.split(r"[,\s]+", park or "") if x.strip()]:
        tid, _, until = part.partition("=")
        tid = tid.strip().upper()
        when = parse_until(until.strip()) if until else None
        if when is None or when <= now:
            raise Refusal("decision: --park %s needs a return date in the future (T3=2026-12-20)" % part)
        put(tid, ("park", until.strip()))
    return decided


def undecided_older(state, newcomer_num, newcomer_from, limit_p, now, decided):
    out = []
    for t in state.tasks.values():
        if _num(t["id"]) >= newcomer_num or t["id"] in decided or not is_open_work(t, now) or t["p"] > limit_p:
            continue
        if set(t.get("from") or []) & set(newcomer_from or []):
            continue                                        # the same request of his: not displaced by itself
        out.append(t)
    out.sort(key=lambda t: (t["p"], _num(t["id"])))
    return out


def displacement_refusal(what, older):
    rows = "; ".join("%s P%d %s (untouched %d d)" % (t["id"], t["p"], cell(t["title"], 50), untouched_days(t, now_utc())) for t in older[:8])
    more = "" if len(older) <= 8 else " and %d more" % (len(older) - 8)
    return Refusal("%s would displace %d older open task%s that have no decision: %s%s. Decide each one: --keep T1,T2 (both run) | "
                   "--finish T3 (this waits until T3 is done) | --park T4=YYYY-MM-DD (T4 comes back by itself on that day)" % (
                       what, len(older), "" if len(older) == 1 else "s", rows, more))


def decision_events(state, newcomer_id, newcomer_title, decided, now):
    """The update events that record each decision, and the list of tasks that the newcomer must wait for."""
    events, after = [], []
    per_day = {}
    for t in state.tasks.values():
        if t["state"] == "parked" and t.get("until"):
            day = to_central(parse_until(t["until"]) or now).date()
            per_day[day] = per_day.get(day, 0) + 1
    for tid, what in decided.items():
        if what[0] == "keep":
            events.append({"ev": "update", "id": tid, "fields": {}, "note": "decision for %s: keep, both run" % newcomer_id})
        elif what[0] == "finish":
            after.append(tid)
            events.append({"ev": "update", "id": tid, "fields": {}, "note": "decision for %s: finish first, %s waits for it" % (
                newcomer_id, newcomer_id)})
        else:
            day = to_central(parse_until(what[1])).date()
            per_day[day] = per_day.get(day, 0) + 1
            if per_day[day] > MAX_PARKED_PER_DAY:
                raise Refusal("park: %d rows would return on %s (at most %d): spread them over other days" % (
                    per_day[day], day, MAX_PARKED_PER_DAY))
            events.append({"ev": "update", "id": tid, "note": "parked until %s for %s" % (what[1], newcomer_id),
                           "fields": {"state": "parked", "until": what[1],
                                      "waits": clip("%s: %s" % (newcomer_id, squash(newcomer_title)), 120)}})
    return events, after


def parse_every(value):
    if not value:
        return None
    m = re.fullmatch(r"(\d{1,3})d", str(value).strip().lower())
    if not m or not 1 <= int(m.group(1)) <= 365:
        raise Refusal("--every is a number of days: 7d")
    return str(value).strip().lower()


def parse_p(value):
    try:
        number = int(value)
    except (TypeError, ValueError):
        raise Refusal("the priority is a number 0 to 3")
    if not 0 <= number <= 3:
        raise Refusal("the priority is a number 0 to 3")
    return number


def check_due(value):
    if value and parse_due(value) is None:
        raise Refusal("the due time %r is not an ISO date or time (2026-12-20 or 2026-12-20T14:00)" % value)


def build_add(state, title, next_step, p=2, due=None, sources=None, owner="claude", ref_state=None, kind="task", program=False,
              every=None, keep=None, finish=None, park=None):
    title = squash(redact(title or ""))
    if len(title) < 3:
        raise Refusal("add: a title is required")
    if not squash(next_step or ""):
        raise Refusal("add: --next (the next step) is required: a task without a next step is a forgotten task")
    if kind not in TASK_KINDS:
        raise Refusal("add: --kind is one of %s" % ", ".join(TASK_KINDS))
    p = parse_p(p)
    check_due(due)
    if kind == "task" and p <= 1 and not due:
        raise Refusal("add: a P0/P1 task needs --due (a date): urgent work with no date is how it gets lost")
    every = parse_every(every)
    now = now_utc()
    sources = expand_ids(sources or [], state) if sources else []
    tid = "T%d" % (state.last_t + 1)
    decided = parse_decisions(state, keep, finish, park, now)
    after, events_before = [], []
    if kind == "task" and (p <= 1 or program):
        older = undecided_older(state, state.last_t + 1, sources, PROGRAM_PRIORITY if program else 1, now, decided)
        if older:
            raise displacement_refusal("a %s" % ("program" if program else "new P%d task" % p), older)
    if decided:
        events_before, after = decision_events(state, tid, title, decided, now)
    events = [{"ev": "task", "id": tid, "title": clip(title, 200), "p": p, "owner": squash(owner or "") or "claude",
               "due": due or None, "next": clip(redact(next_step), 300), "from": sources, "state": "open", "kind": kind,
               "program": bool(program), "after": after, "every": every}]
    if sources:
        events.append({"ev": "verdict", "ids": sources, "kind": "task", "value": tid, "note": None, "of": None, "check": None})
    return events + events_before


def build_update(ledger, tid, **fields):
    """The events of one update: the update itself, then the decisions that a --program records. Returns a list."""
    task = ledger.tasks.get(tid)
    if task is None:
        raise Refusal("%s does not exist" % tid)
    now = now_utc()
    keep, finish, park = fields.pop("keep", None), fields.pop("finish", None), fields.pop("park", None)
    program = bool(fields.pop("program", False))
    note = squash(redact(fields.pop("note", None) or ""))
    changes = {}
    if fields.get("title") is not None:
        title = squash(redact(fields["title"]))
        if len(title) < 3:
            raise Refusal("update: a title is required")
        changes["title"] = clip(title, 200)
    if fields.get("next") is not None:
        if not squash(fields["next"]):
            raise Refusal("update: --next may not be empty")
        changes["next"] = clip(redact(fields["next"]), 300)
    if fields.get("p") is not None:
        changes["p"] = parse_p(fields["p"])
    if fields.get("due") is not None:
        due = None if fields["due"].lower() in ("", "none", "clear") else fields["due"]
        check_due(due)
        changes["due"] = due
    if fields.get("owner") is not None:
        changes["owner"] = squash(fields["owner"]) or "claude"
    if fields.get("state") is not None:
        new = fields["state"]
        if new == "parked":
            raise Refusal("update: use `park %s --until <date> --waits \"<what it waits for>\"`" % tid)
        if new not in LIVE_STATES:
            raise Refusal("update: --state is one of %s (use close or drop to end a task)" % ", ".join(LIVE_STATES))
        if task["state"] in ("done", "dropped") and not note:
            raise Refusal("update: reopening a %s task needs --note (why it is open again)" % task["state"])
        changes["state"] = new
    new_p = changes.get("p", task["p"])
    if task.get("kind", "task") == "task" and new_p <= 1 and not changes.get("due", task.get("due")) and ("p" in changes or "due" in changes):
        raise Refusal("update: a P0/P1 task needs --due (a date)")                # also for `--due clear` on a P0/P1
    new_state = changes.get("state", task["state"])
    promoted = new_p <= 1 < task["p"]                                             # P2/P3 becomes P0/P1: the guards of `add` hold here too
    if changes.get("state") == "running" and task["state"] != "running":
        waits = [t for t in task.get("after", []) if t in ledger.tasks and is_open_work(ledger.tasks[t], now)]
        if waits:
            raise Refusal("update: %s waits for %s to be done first (decision: finish first)" % (tid, ", ".join(waits)))
    if task.get("kind", "task") == "task" and new_p <= 1 and new_state == "running" and (task["state"] != "running" or promoted):
        doing = [t["id"] for t in ledger.tasks.values() if t["id"] != tid and t["state"] == "running" and t["p"] <= 1
                 and t.get("kind", "task") == "task"]
        if len(doing) >= MAX_DOING:
            raise Refusal("update: %d P0/P1 tasks are already running (%s; at most %d): finish, park or wait one of them first" % (
                len(doing), ", ".join(doing), MAX_DOING))
    extra, after = [], list(task.get("after", []))
    decided = parse_decisions(ledger, keep, finish, park, now)
    if promoted and task.get("kind", "task") == "task" and is_open_work(task, now) and not (program and not task.get("program")):
        older = undecided_older(ledger, _num(tid), task.get("from") or [], 1, now, decided)
        if older:
            raise displacement_refusal("raising %s to P%d" % (tid, new_p), older)
    if program and not task.get("program"):
        if task.get("kind", "task") != "task":
            raise Refusal("update: only a task can be a program")
        older = undecided_older(ledger, _num(tid), task.get("from") or [], PROGRAM_PRIORITY, now, decided)
        if older:
            raise displacement_refusal("making %s a program" % tid, older)
        changes["program"] = True
    if decided:
        extra, more = decision_events(ledger, tid, task["title"], decided, now)
        for t in more:
            if t not in after:
                after.append(t)
        if after != task.get("after", []):
            changes["after"] = after
    if not changes and not note and not extra:
        raise Refusal("update: nothing to change (a field or --note)")
    if task["state"] in ("done", "dropped") and "state" not in changes:
        raise Refusal("update: %s is %s; reopen it with --state open --note ..." % (tid, task["state"]))
    return [{"ev": "update", "id": tid, "fields": changes, "note": clip(note, 400) or None}] + extra


def build_park(state, tid, until, waits, reason=None):
    task = state.tasks.get(tid)
    if task is None:
        raise Refusal("%s does not exist" % tid)
    if task["state"] in ("done", "dropped"):
        raise Refusal("%s is already %s" % (tid, task["state"]))
    now = now_utc()
    when = parse_until(until or "")
    if when is None or when <= now:
        raise Refusal("park: --until is a date in the future (2026-12-20): the task is open again by itself on that day")
    if len(squash(waits or "")) < 3:
        raise Refusal("park: --waits is required: what does it wait for? (a parked task with no reason is a dropped one)")
    day = to_central(when).date()
    same = [t["id"] for t in state.tasks.values() if t["id"] != tid and t["state"] == "parked" and t.get("until")
            and to_central(parse_until(t["until"]) or now).date() == day]
    if len(same) >= MAX_PARKED_PER_DAY:
        raise Refusal("park: %d rows already return on %s (at most %d: %s): choose another day" % (
            len(same), day, MAX_PARKED_PER_DAY, ", ".join(same)))
    return {"ev": "update", "id": tid, "note": clip(redact("parked until %s; waits for: %s%s" % (
        until, squash(waits), "; " + squash(reason) if reason else "")), 400),
        "fields": {"state": "parked", "until": until.strip(), "waits": clip(redact(squash(waits)), 160)}}


def build_program(state, tid, before=None, keep=None, park=None):
    """Makes an open task a program and records the decision for each older open task: --before = finish those first."""
    return build_update(state, tid, program=True, finish=before, keep=keep, park=park)


def check_kind_proof(kind, proof):
    """One proof that fits the kind of the row: a task needs a commit, version, file, issue or game line; a rule needs its file;
    a question needs `answer: <the answer, 10 characters or more>` or any of the proofs of a task. Returns (ok, how, why)."""
    proof = squash(proof or "")
    if kind == "rule":
        ok = bool(proof) and rule_file_exists(proof)
        return (True, "rule file", "") if ok else (False, "", "a rule is closed by the file that holds it (%r does not exist)" % proof)
    if kind == "question" and re.match(r"(?i)answer:\s*\S", proof):
        if len(proof.split(":", 1)[1].strip()) >= 10:
            return True, "answer (NOT checked)", ""
        return False, "", "the answer is too short"
    return check_proof(proof)


def build_close(state, tid, proof):
    """Returns a list: the close event, and the next task when the task repeats (--every)."""
    task = state.tasks.get(tid)
    if task is None:
        raise Refusal("%s does not exist" % tid)
    if task["state"] in ("done", "dropped"):
        raise Refusal("%s is already %s" % (tid, task["state"]))
    ok, how, why = check_kind_proof(task.get("kind", "task"), proof)
    if not ok:
        raise Refusal("close refused: the proof does not resolve: %s" % why)
    events = [{"ev": "close", "id": tid, "proof": clip(redact(proof), 300), "check": how}]
    if task.get("every"):
        days = int(task["every"][:-1])
        due = (to_central(now_utc()) + dt.timedelta(days=days)).strftime("%Y-%m-%d")
        events.append({"ev": "task", "id": "T%d" % (state.last_t + 1), "title": task["title"], "p": task["p"],
                       "owner": task["owner"], "due": due, "next": task["next"], "from": [], "state": "open",
                       "kind": task.get("kind", "task"), "program": False, "after": [], "every": task["every"]})
    return events


def build_drop(state, tid, reason):
    task = state.tasks.get(tid)
    if task is None:
        raise Refusal("%s does not exist" % tid)
    if task["state"] in ("done", "dropped"):
        raise Refusal("%s is already %s" % (tid, task["state"]))
    if len(squash(reason or "")) < 3:
        raise Refusal("drop: --reason is required (only he, or a recorded decision, drops a task)")
    return {"ev": "drop", "id": tid, "reason": clip(redact(reason), 300)}


# ---------------------------------------------------------------------------------------------------------- the briefing

def task_sort_key(task, now):
    """Overdue first; then by priority; inside a priority the OLDEST first (a young task never hides an old one)."""
    due = parse_due(task.get("due"))
    overdue = bool(due and due < now and task["state"] != "parked")
    return (0 if overdue else 1, task["p"], task.get("created") or "")


def is_overdue(task, now):
    due = parse_due(task.get("due"))
    return bool(due and due < now and task["state"] in LIVE_STATES and not is_parked(task, now)
                and task.get("kind", "task") == "task")


def agent_status(row, state, now, runs=None):
    """'running', 'UNKNOWN' or 'ended' for an agent row."""
    start = row.get("start")
    if not start or row.get("end"):
        return "ended"
    when = parse_iso(start.get("at"))
    session = start.get("session")
    path = next((f for f in transcript_files() if os.path.basename(f)[:-6] == session), None)
    try:
        last = dt.datetime.fromtimestamp(os.path.getmtime(path), UTC) if path else None
    except OSError:
        last = None
    if last is None or (now - last).total_seconds() > AGENT_UNKNOWN_AFTER:
        return "UNKNOWN"
    for run in runs if runs is not None else read_runs():
        if run.get("hook") == "session-start" and run.get("session") == session and run.get("source") in ("startup", "resume") \
                and when and (parse_iso(run.get("at")) or now) > when:
            return "UNKNOWN"
    return "running"


def first_session_start(limit_bytes=200000):
    """When the session-start hook ran for the first time: the time of the install. From the START of the file: read_runs() reads
    its end, so in a long file the oldest row it returns is later than the install."""
    try:
        with open(runs_path(), "rb") as fh:
            rows = fh.read(limit_bytes).split(b"\n")
    except OSError:
        return None
    for raw in rows:
        try:
            row = json.loads(raw)
        except ValueError:
            continue
        if isinstance(row, dict) and row.get("hook") == "session-start" and parse_iso(row.get("at")):
            return parse_iso(row.get("at"))
    return None


def read_runs(limit_bytes=400000):
    try:
        with open(runs_path(), "rb") as fh:
            fh.seek(0, os.SEEK_END)
            size = fh.tell()
            fh.seek(max(0, size - limit_bytes))
            data = fh.read()
    except OSError:
        return []
    rows = []
    for raw in data.split(b"\n")[1 if size > limit_bytes else 0:]:
        try:
            row = json.loads(raw)
        except ValueError:
            continue
        if isinstance(row, dict):
            rows.append(row)
    return rows


def active_agents(state, now):
    runs = read_runs()
    out = []
    for ident, row in state.agents.items():
        start = row.get("start")
        if not start or row.get("end"):
            continue
        when = parse_iso(start.get("at"))
        if when and (now - when).total_seconds() > AGENT_RELEVANT:
            continue
        out.append((ident, row, agent_status(row, state, now, runs)))
    out.sort(key=lambda item: item[1]["start"].get("at") or "", reverse=True)
    return out


def last_audit():
    try:
        with open(os.path.join(data_dir(), "audit-last.json"), encoding="utf-8") as fh:
            return json.load(fh)
    except (OSError, ValueError):
        return None


def health_line(state, now):
    saved = load_sync_state()
    synced = parse_iso(saved.get("last_sync"))
    audit = last_audit()
    audited = parse_iso((audit or {}).get("at"))
    parts = []
    parts.append("last sync %s ago" % age_text((now - synced).total_seconds()) if synced else "NEVER SYNCED")
    stale = audited is None or (now - audited).total_seconds() > 2 * 3600
    if audited is None:
        parts.append("THE SCHEDULED AUDIT HAS NEVER RUN")
    elif stale:
        parts.append("THE SCHEDULED AUDIT HAS NOT RUN FOR %s" % age_text((now - audited).total_seconds()).upper())
    else:
        parts.append("last audit %s ago" % age_text((now - audited).total_seconds()))
    if audit is not None:
        parts.append("%d finding%s" % (len(audit.get("findings", [])), "" if len(audit.get("findings", [])) == 1 else "s"))
    alert = repair_alert(now)
    if alert:
        parts.append(alert)
    return "TASK LEDGER: " + "; ".join(parts) + "."


def repair_alert(now):
    try:
        with open(os.path.join(data_dir(), "repair-last.json"), encoding="utf-8") as fh:
            info = json.load(fh)
    except (OSError, ValueError):
        return ""
    when = parse_iso(info.get("at"))
    if when and (now - when).total_seconds() < 3 * 86400:
        return "LEDGER REPAIRED %s: %s" % (cst(info.get("at")), info.get("what", "")[:120])
    return ""


def fmt_msg(m, width=160):
    text = m["text"] or ("(%d image%s only)" % (m["images"], "" if m["images"] == 1 else "s"))
    flag = " [UNDELIVERED]" if m.get("undelivered") else ""
    return "%s %s%s %s" % (m["id"], cst(m["at"]), flag, clip(text, width))


def fmt_task(t, now, brief=True):
    due = ""
    if t.get("due"):
        due = " due %s%s" % (t["due"], " OVERDUE" if is_overdue(t, now) else "")
    tags = ""
    if t.get("kind", "task") != "task":
        tags += " [%s]" % t["kind"]
    if t.get("program"):
        tags += " [PROGRAM]"
    if t.get("parkings", 0) >= 2:
        tags += " [parked %dx]" % t["parkings"]
    if t.get("state") == "parked":
        tags += " until %s, waits for: %s" % (t.get("until"), clip(t.get("waits") or "", 60))
    return "%s P%d %s%s | %s | next: %s%s | untouched %d d" % (t["id"], t["p"], t["state"], tags, clip(t["title"], 80),
                                                               clip(t["next"], 100), due, untouched_days(t, now))


def groups(state, now):
    """The rows of every table of the brief, the view and the board, in one place."""
    g = {}
    g["missing"] = sorted((m for m in state.msgs.values() if not m["verdict"]), key=lambda m: m["at"], reverse=True)
    open_work = [t for t in state.tasks.values() if is_open_work(t, now)]
    g["oldest"] = sorted(open_work, key=lambda t: (t.get("created") or "", _num(t["id"])))[:3]
    g["back"] = sorted((t for t in state.tasks.values() if back_from_parking(t, now)), key=lambda t: parse_until(t["until"]))
    g["working"] = sorted((t for t in state.tasks.values() if t["state"] in WORKING_STATES), key=lambda t: task_sort_key(t, now))
    g["parked"] = sorted((t for t in state.tasks.values() if is_parked(t, now)), key=lambda t: parse_until(t["until"]))
    g["twice"] = sorted((t for t in state.tasks.values() if t["state"] in LIVE_STATES and t.get("parkings", 0) >= 2),
                        key=lambda t: (-t["parkings"], t.get("created") or ""))
    g["waiting"] = sorted((t for t in state.tasks.values() if t["state"] == "waiting-owner"), key=lambda t: (t["p"], t.get("created") or ""))
    g["agents"] = active_agents(state, now)
    return g


def silent_exits(state, day=None, now=None):
    """The verdicts context, answered and dropped (and every fault) of one Central day, for a second reader: [(msg, verdict row)]."""
    now = now or now_utc()
    day = day or to_central(now).strftime("%Y-%m-%d")
    out = []
    for m in state.msgs.values():
        for row in m["history"]:
            when = parse_iso(row.get("at"))
            if when and to_central(when).strftime("%Y-%m-%d") == day and (row.get("kind") in ("context", "answered", "dropped")
                                                                         or row.get("fault")):
                out.append((m, row))
    out.sort(key=lambda item: item[1].get("at") or "")
    return out


def per_day(state, days=14, now=None):
    """[(day, asked, finished)] for the last days: his messages typed against the tasks closed."""
    now = now or now_utc()
    asked, done = {}, {}
    for m in state.msgs.values():
        when = parse_iso(m["at"])
        if when:
            day = to_central(when).strftime("%Y-%m-%d")
            asked[day] = asked.get(day, 0) + 1
    for t in state.tasks.values():
        closed = parse_iso(t.get("closed_at"))
        if closed and t["state"] == "done":
            day = to_central(closed).strftime("%Y-%m-%d")
            done[day] = done.get(day, 0) + 1
    rows = []
    for back in range(days):
        day = (to_central(now) - dt.timedelta(days=back)).strftime("%Y-%m-%d")
        rows.append((day, asked.get(day, 0), done.get(day, 0)))
    return rows


def build_brief(state, session=None, cap=9000, now=None, hook=False):
    """The text a chat gets at its start: health, the oldest open work, what came back, messages without a verdict, tasks,
    parked, waiting-owner, agents, how to use it. The oldest open tasks and the returns stand first: the cap cannot hide them."""
    now = now or now_utc()
    out = [health_line(state, now)]
    left_out = []
    g = groups(state, now)

    def section(title, rows, show, share=None):
        if not rows:
            return
        used = sum(len(x) + 1 for x in out)
        start = used
        head = "%s (%d):" % (title, len(rows))
        out.append(head)
        shown = 0
        for row in rows:
            line = "  " + show(row)
            reserve = 900 if title != "HOW TO USE" else 0
            if used + len(line) + len(head) + reserve > cap or (share and used - start + len(line) > share * cap):
                break
            out.append(line)
            used += len(line) + 1
            shown += 1
        if shown < len(rows):
            left_out.append((title, len(rows) - shown))

    section("OLDEST OPEN TASKS (whatever their priority)", g["oldest"], lambda t: fmt_task(t, now))
    section("BACK FROM PARKING (their day came: do, park again or drop)", g["back"], lambda t: fmt_task(t, now))
    missing = g["missing"]
    missing.sort(key=lambda m: (m.get("session") != session, _neg(m["at"])))
    section("MESSAGES WITHOUT A VERDICT", missing, fmt_msg, share=0.4)
    section("TASKS", g["working"], lambda t: fmt_task(t, now))
    section("PARKED TWICE OR MORE (decide: do or drop)", g["twice"], lambda t: fmt_task(t, now))
    section("PARKED", g["parked"], lambda t: fmt_task(t, now), share=0.15)
    section("WAITING FOR THE MAINTAINER", g["waiting"], lambda t: fmt_task(t, now))
    section("BACKGROUND AGENTS NOT ENDED", g["agents"], lambda a: "%s %s %s %s session %s | %s" % (
        a[0][:12], a[2], cst(a[1]["start"].get("at")), a[1]["start"].get("kind", ""), (a[1]["start"].get("session") or "")[:8],
        a[1]["start"].get("description", "")))
    exits = silent_exits(state, now=now)
    if exits:
        out.append("SILENT EXITS TODAY: %d (context, answered, dropped) for a second reader: %s -B %s verdicts --review" % (
            len(exits), PYTHON, SELF))
    if left_out:
        out.append("LEFT OUT (cap %d characters): %s. Show all: %s -B %s list --missing | list --all" % (
            cap, ", ".join("%d %s" % (n, t.lower()) for t, n in left_out), PYTHON, SELF))
    out.append("HOW TO USE: every message of his is a row; none may end without a verdict and its proof. Commands: %s -B %s ..." %
               (PYTHON, SELF))
    out.append("  verdict M1 M2-M9 task T<n>[,T<m>] | done <proof> | answered \"answer: <text>\" | rule <file> --replaces <rule|none> | "
               "context --of M<n> | dropped <reason> --quote \"<his words>\"   (--parts N when a message holds N requests)")
    out.append("  add \"<title>\" --next \"<step>\" [--p 1 --due 2026-12-20 (P0/P1 need a date)] [--kind question|rule] [--every 7d] "
               "--from M1 ; update T1 --state running --next \"...\" ; close T1 --proof <commit|vX.Y.Z|file|issue #N|game: \"line\">")
    out.append("  A new P0/P1 task or a --program needs a decision on each older open task: --keep T1 | --finish T2 | --park T3=2026-12-20 ;"
               " park T3 --until 2026-12-20 --waits \"<what for>\" ; note \"<a message that no transcript holds>\"")
    out.append("  A task is closed only with a proof; a new chat starts from this text, not from a summary.")
    text = "\n".join(out)
    limit = 10000 if hook else cap + 1500
    if len(text) > limit:                                       # never cut silently: say so
        text = text[:limit - 120].rsplit("\n", 1)[0] + "\nCUT: the text was longer than %d characters; run brief or list for all rows." % limit
    return text


def _neg(stamp):
    return "".join(chr(255 - ord(c)) if c.isdigit() else c for c in (stamp or ""))


# ------------------------------------------------------------------------------------------------------------------ hooks

def log_run(row):
    try:
        os.makedirs(data_dir(), exist_ok=True)
        row.setdefault("at", iso(now_utc()))
        with open(runs_path(), "ab") as fh:
            fh.write((ascii_json(row) + "\n").encode("ascii"))
    except OSError:
        pass


def last_assistant_time(path, window=1 << 18, limit=16 << 20):
    """The time of the last assistant row of a transcript (read from its end, in growing windows up to `limit`: a pasted screenshot
    after the last reply can be bigger than the first window), or None."""
    try:
        size = os.path.getsize(path)
    except OSError:
        return None
    while True:
        try:
            with open(path, "rb") as fh:
                fh.seek(max(0, size - window))
                data = fh.read()
        except OSError:
            return None
        lines = data.split(b"\n")
        for raw in reversed(lines[1:] if size > window else lines):
            if b'"type":"assistant"' not in raw:
                continue
            try:
                row = json.loads(raw)
            except ValueError:
                continue
            if row.get("type") == "assistant":
                return parse_iso(row.get("timestamp"))
        if window >= size or window >= limit:
            return None
        window *= 4


def hook_payload():
    try:
        data = sys.stdin.read()
        payload = json.loads(data) if data.strip() else {}
        return payload if isinstance(payload, dict) else {}
    except (OSError, ValueError):
        return {}


def run_hook(name, payload, out):
    """One hook run. Returns the exit code. Any error: allow, and an error row (the hook fails OPEN)."""
    started = time.monotonic()
    session = payload.get("session_id") if isinstance(payload.get("session_id"), str) else None
    row = {"hook": name, "session": session, "source": payload.get("source")}
    try:
        if payload.get("agent_id"):
            row["result"] = "skipped"
            row["detail"] = "subagent"
            return 0
        extra = [payload["transcript_path"]] if isinstance(payload.get("transcript_path"), str) else []
        if name == "session-start":
            result = sync(session=None, extra=extra, budget=10, lock_wait=HOOK_LOCK_WAIT)
            try:
                with Ledger(wait=HOOK_LOCK_WAIT) as led:
                    state = led.state
            except LockTimeout:                                   # the brief is still printed, from the file as it is
                state = replay()
                result["partial"] = result["locked"] = True
            out.write(build_brief(state, session, hook=True) + "\n")
            row.update(result="partial" if result["partial"] else "pass", new=result["new"], partial=result["partial"])
            if result["partial"]:
                row["detail"] = "the lock was held for more than %.0f s" % HOOK_LOCK_WAIT if result["locked"] else "the time budget ran out"
        else:
            result = sync(session=session, extra=extra, budget=1.5, lock_wait=HOOK_LOCK_WAIT) if session else None
            state = safe_replay(wait=HOOK_LOCK_WAIT)
            missing = stop_missing(state, session, extra[0] if extra else None, now_utc())
            row.update(result="pass", missing=len(missing))
            if (result and result["partial"]) or state.locked_out:    # the state may be stale: never logged as a pass
                row["result"] = "partial"
                row["detail"] = "the lock was held for more than %.0f s" % HOOK_LOCK_WAIT if (
                    state.locked_out or result["locked"]) else "the time budget ran out"
            if missing:
                if payload.get("stop_hook_active"):
                    row["result"] = "escaped"
                else:
                    row["result"] = "block"
                    out.write(json.dumps({"decision": "block", "reason": stop_reason(missing)}) + "\n")
        return 0
    except Exception as exc:                                    # fail OPEN: a broken hook never traps the chat
        row["result"] = "error"
        row["detail"] = ("%s: %s" % (type(exc).__name__, exc))[:200]
        return 0
    finally:
        row["ms"] = int((time.monotonic() - started) * 1000)
        log_run(row)


def stop_missing(state, session, transcript, now):
    """Messages of THIS session with no verdict. One that arrived after the final reply, less than 20 s ago, is exempt."""
    if not session:
        return []
    final = last_assistant_time(transcript) if transcript else None
    missing = []
    for msg in state.msgs.values():
        if msg.get("session") != session or msg["verdict"]:
            continue
        when = parse_iso(msg["at"])
        if when and final and when > final and (now - when).total_seconds() < STOP_GRACE:
            continue
        missing.append(msg)
    return missing


def stop_reason(missing):
    missing = sorted(missing, key=lambda m: m["at"], reverse=True)          # the newest first: it is the one just typed
    rows = ["  " + fmt_msg(m, 100) for m in missing[:8]]
    more = "" if len(missing) <= 8 else "\n  ...and %d more: %s -B %s list --missing" % (len(missing) - 8, PYTHON, SELF)
    return ("TASK LEDGER: %d message%s of this chat %s no verdict. Give each one before you stop (no message may end without "
            "a verdict and its proof):\n%s%s\nCommands: %s -B %s verdict <ids> task T<n> | done <proof> | answered \"answer: <text>\" | rule <file> | "
            "context --of M<n> | dropped <reason> --quote \"<his words>\". A new task: %s -B %s add \"<title>\" --next \"<step>\" "
            "--from <id> (several requests in one message: one task each, or --parts N)." %
            (len(missing), "" if len(missing) == 1 else "s", "has" if len(missing) == 1 else "have", "\n".join(rows), more,
             PYTHON, SELF, PYTHON, SELF))


# ------------------------------------------------------------------------------------------------ backup and repair

def backup_ledger_path():
    return os.path.join(backup_dir(), "ledger.jsonl")


def file_size(path):
    try:
        return os.path.getsize(path)
    except OSError:
        return None


def read_bytes(path):
    try:
        with open(path, "rb") as fh:
            return fh.read()
    except OSError:
        return None


def torn_start(data):
    """Where the last line of the ledger starts when that line is torn (not a whole JSON event); len(data) when it is whole. Only this
    tail is ever cut: a broken line in the middle is another case (report_bad_lines)."""
    end = len(data.rstrip())
    start = data.rfind(b"\n", 0, end) + 1
    try:
        ev = json.loads(data[start:end])
        return len(data) if isinstance(ev, dict) and "ev" in ev else start
    except ValueError:
        return start


def last_line_status(data):
    """'ok', 'no-lf' (a whole last line without its LF) or 'broken' (the last line is not a JSON event)."""
    if not data.strip():
        return "ok"
    last = data.rstrip(b"\n").split(b"\n")[-1]
    try:
        ev = json.loads(last)
        good = isinstance(ev, dict) and "ev" in ev
    except ValueError:
        good = False
    if not good:
        return "broken"
    return "ok" if data.endswith(b"\n") else "no-lf"


def record_repair(what):
    sys.stderr.write("LEDGER ALERT: %s\n" % what)
    stamp = iso(now_utc())
    try:
        os.makedirs(data_dir(), exist_ok=True)
        atomic_write(os.path.join(data_dir(), "repair-last.json"), json.dumps({"at": stamp, "what": what}).encode("utf-8"))
        with open(os.path.join(data_dir(), "repairs.log"), "ab") as fh:
            fh.write(("%s %s\n" % (stamp, what)).encode("ascii", "replace"))
    except OSError:
        pass


def reset_sync_offsets():
    """After a repair the offsets may be ahead of the ledger: forget them, so that the transcripts are read again."""
    saved = load_sync_state()
    saved["files"] = {}
    save_sync_state(saved)


def keep_damaged(path, data, label):
    name = "%s.%s-%s" % (os.path.basename(path), label, iso(now_utc()).replace(":", ""))
    try:
        atomic_write(os.path.join(os.path.dirname(path), name), data)
    except OSError:
        pass
    return name


def had_transcript_state():
    """True when the sync cache says that transcripts were read: a ledger that is empty now has lost something."""
    return bool(load_sync_state().get("files"))


def bad_lines_chunk(data):
    """(line numbers, their bytes) of the lines in the middle of the ledger that are not events."""
    _, bad = parse_ledger_bytes(data)
    lines = data.split(b"\n")
    return bad, b"\n".join(lines[n - 1] for n in bad) + (b"\n" if bad else b"")


def bad_lines_marker():
    return os.path.join(data_dir(), "bad-lines.json")


def bad_lines_told(chunk):
    try:
        with open(bad_lines_marker(), encoding="utf-8") as fh:
            return json.load(fh).get("digest") == digest(chunk.decode("latin-1"))
    except (OSError, ValueError, AttributeError):
        return False


def report_bad_lines(data):
    """Lines in the middle of the ledger that are not events: kept aside (once), told (once), skipped by the replay; the lines after
    them stay. Returns the texts to tell."""
    bad, chunk = bad_lines_chunk(data)
    if not bad or bad_lines_told(chunk):
        return []
    name = keep_damaged(ledger_path(), chunk, "broken-line")
    atomic_write(bad_lines_marker(), json.dumps({"digest": digest(chunk.decode("latin-1")), "lines": bad[:50]}).encode("utf-8"))
    return ["%d line%s in the MIDDLE of the ledger %s not an event (line %s): kept as %s and skipped; the lines after %s stay" % (
        len(bad), "" if len(bad) == 1 else "s", "is" if len(bad) == 1 else "are", ", ".join(str(n) for n in bad[:5]), name,
        "it" if len(bad) == 1 else "them")]


def ensure_ledger():
    """Called with the lock held, before each replay: a missing, empty, shortened or broken ledger is repaired from the backup, and it is
    SAID, loudly (stderr, repair-last.json, repairs.log, the health line, the audit). It never starts empty in silence.
    A ledger of 0 bytes (or only blanks) counts as missing. Returns the list of what it did."""
    path, bpath = ledger_path(), backup_ledger_path()
    data, backup = read_bytes(path), read_bytes(bpath)
    if backup is not None and not backup.strip():
        backup = None                                            # an empty backup is no backup
    did = []
    if data is None or not data.strip():
        word = "MISSING" if data is None else "EMPTY (%d bytes)" % len(data)
        if backup:
            if data:
                keep_damaged(path, data, "blank")
            atomic_write(path, backup)
            did.append("the ledger was %s: restored from the backup (%d bytes); messages of his after the backup are read "
                       "again from the transcripts and get NEW M numbers" % (word, len(backup)))
        elif data is None and os.path.exists(state_path()) or data is not None and had_transcript_state():
            did.append("the ledger was %s and there is NO BACKUP: it starts empty, and every message is read again from the "
                       "transcripts (all verdicts and tasks are LOST)" % word)
        if did:
            reset_sync_offsets()
    else:
        good = torn_start(data)
        status = last_line_status(data)
        shorter = backup is not None and len(backup) > len(data)
        if status != "ok" or shorter:
            usable = backup is not None and len(backup) > good and backup.startswith(data[:good])
            if usable:
                keep_damaged(path, data, "damaged")
                atomic_write(path, backup)
                did.append("the ledger was %s (%d bytes, backup %d): restored from the longer backup" % (
                    "BROKEN at its last line" if status == "broken" else "SHORTER than its backup", len(data), len(backup)))
            elif status == "no-lf":
                with open(path, "ab") as fh:
                    fh.write(b"\n")
                did.append("the last line of the ledger had no line end: added")
            elif status == "broken":
                name = keep_damaged(path, data[good:], "broken-tail")
                with open(path, "r+b") as fh:
                    fh.truncate(good)
                did.append("the last line of the ledger was BROKEN (%d bytes cut, kept as %s)" % (len(data) - good, name))
            elif shorter:
                did.append("the ledger is SHORTER than its backup and does not match it: NOT repaired (run `repair`)")
            if did:
                reset_sync_offsets()
        told = report_bad_lines(read_bytes(path) or b"")
        if told:
            did += told
            reset_sync_offsets()
    for text in did:
        record_repair(text)
    return did


def integrity_report():
    """A deep, read-only look for the audit: a list of problems (shorter than the backup, a broken line, divergence)."""
    data, backup = read_bytes(ledger_path()), read_bytes(backup_ledger_path())
    if data is None:
        return ["the ledger file is missing"]
    problems = []
    bad, chunk = bad_lines_chunk(data)
    if bad and not bad_lines_told(chunk):
        problems.append("the ledger has %d line%s that is not an event (line %s)" % (
            len(bad), "" if len(bad) == 1 else "s", ", ".join(str(n) for n in bad[:5])))
    if backup is not None:
        if len(backup) > len(data):
            problems.append("the ledger (%d bytes) is shorter than its backup (%d bytes)" % (len(data), len(backup)))
        elif not data.startswith(backup):
            problems.append("the ledger and its backup DIVERGE (the backup is not the start of the ledger)")
    elif data:
        problems.append("there is no backup of the ledger (%s)" % backup_ledger_path())
    return problems


def backup_now(force=False):
    """Copy the ledger to the backup folder (atomically) and keep one dated copy a day for 60 days. The newest backup is never
    overwritten by a ledger that is shorter than it or does not start with it (that is damage, not history): the copy is then
    refused and said so (`repair --accept` takes the ledger as it is). Returns an error text or ''."""
    data = read_bytes(ledger_path())
    if data is None:
        return "no ledger to copy"
    error = ""
    try:
        folder = backup_dir()
        os.makedirs(folder, exist_ok=True)
        old = read_bytes(backup_ledger_path())
        if old and not force and not data.startswith(old):
            error = "the ledger is not the continuation of the backup (it is %s): the backup was NOT overwritten" % (
                "shorter" if len(data) < len(old) else "different")
        else:
            if old and force and old != data:
                keep_damaged(backup_ledger_path(), old, "replaced")
            atomic_write(backup_ledger_path(), data)
            today = to_central(now_utc()).strftime("%Y-%m-%d")
            atomic_write(os.path.join(folder, "ledger-%s.jsonl" % today), data)
            cutoff = (to_central(now_utc()) - dt.timedelta(days=60)).strftime("%Y-%m-%d")
            for name in os.listdir(folder):
                m = re.fullmatch(r"ledger-(\d{4}-\d\d-\d\d)\.jsonl", name)
                if m and m.group(1) < cutoff:
                    os.remove(os.path.join(folder, name))
    except OSError as exc:
        error = "%s: %s" % (type(exc).__name__, exc)
    # backup-last.json: `at` is the time of the last TRY, `last_good` the time of the last backup that worked. An independent check reads
    # last_good, and a failed try shows its error (it must never look like a fresh backup).
    try:
        path = os.path.join(data_dir(), "backup-last.json")
        try:
            with open(path, encoding="utf-8") as fh:
                previous = json.load(fh)
        except (OSError, ValueError):
            previous = {}
        good = iso(now_utc()) if not error else previous.get("last_good") or (previous.get("at") if previous.get("ok") else None)
        atomic_write(path, json.dumps({"at": iso(now_utc()), "ok": not error, "error": error, "bytes": len(data),
                                       "last_good": good}).encode("utf-8"))
    except OSError:
        pass
    return error


def backup_after_write(state, why):
    error = backup_now()
    if error:
        sys.stderr.write("LEDGER BACKUP FAILED: %s\n" % error)


def safe_replay(wait=60.0):
    """A replay for the commands that only read: the cheap checks first, the repair (under the lock) only when one is needed.
    A lock that stays taken for longer than `wait` leaves the state as it is on disk (`state.locked_out` says so)."""
    locked_out = False
    path, bpath = ledger_path(), backup_ledger_path()
    size, bsize = file_size(path), file_size(bpath)
    suspicious = (size is None and (bsize is not None or os.path.exists(state_path()))) or (size is not None and bsize is not None and size < bsize)
    if not suspicious and size == 0:
        suspicious = had_transcript_state()
    if not suspicious and size:
        try:
            with open(path, "rb") as fh:
                suspicious = size < 4096 and not fh.read().strip()
                fh.seek(-1, os.SEEK_END)
                suspicious = suspicious or fh.read(1) != b"\n"
        except OSError:
            suspicious = True
    if suspicious:
        try:
            with Lock(data_dir(), wait):
                ensure_ledger()
        except LockTimeout:
            locked_out = True
    state = replay()
    if state.bad_lines and not bad_lines_told(bad_lines_chunk(read_bytes(path) or b"")[1]):     # a broken line in the middle
        try:
            with Lock(data_dir(), wait):
                ensure_ledger()
        except LockTimeout:
            locked_out = True
        state = replay()
    state.locked_out = locked_out
    return state


# ----------------------------------------------------------------------------------------------------------------- render

BEGIN_MARK = re.compile(rb"<!-- tasks:begin\b[^>]*-->")
END_MARK = b"<!-- tasks:end -->"


def cell(text, width=100):
    return clip(redact(str(text or "")), width).replace("|", "/")


def tables(state, now, full=False):
    """[(title, columns, rows)]: the tables of the view (open-tasks.md) and, with full, of the board. Message text: 100 characters."""
    g = groups(state, now)
    out = []
    out.append(("Messages without a verdict", ["id", "time (Central)", "chat", "text"],
                [[m["id"], cst(m["at"]), (m.get("session") or "")[:8], cell(m["text"] or "(%d image only)" % m["images"])]
                 for m in g["missing"]]))
    task_cols = ["id", "P", "state", "title", "next", "due", "untouched"]

    def task_row(t):
        return [t["id"], t["p"], t["state"] + (" [%s]" % t["kind"] if t.get("kind", "task") != "task" else ""), cell(t["title"]),
                cell(t["next"]), (t.get("due") or "") + (" OVERDUE" if is_overdue(t, now) else ""), "%d d" % untouched_days(t, now)]
    out.append(("Oldest open tasks", task_cols, [task_row(t) for t in g["oldest"]]))
    out.append(("Back from parking", ["id", "P", "title", "parked until", "waited for", "parked"],
                [[t["id"], t["p"], cell(t["title"]), t["until"], cell(t.get("waits")), "%dx" % t["parkings"]] for t in g["back"]]))
    out.append(("Tasks", task_cols, [task_row(t) for t in g["working"]]))
    out.append(("Parked", ["id", "P", "title", "returns", "waits for", "parked"],
                [[t["id"], t["p"], cell(t["title"]), t["until"], cell(t.get("waits")), "%dx" % t["parkings"]] for t in g["parked"]]))
    out.append(("Parked twice or more", ["id", "P", "state", "title", "parked"],
                [[t["id"], t["p"], t["state"], cell(t["title"]), "%dx" % t["parkings"]] for t in g["twice"]]))
    out.append(("Waiting for the maintainer", ["id", "P", "title", "next"], [[t["id"], t["p"], cell(t["title"]), cell(t["next"])] for t in g["waiting"]]))
    out.append(("Background agents not ended", ["id", "status", "started (Central)", "chat", "what"],
                [[i[:12], st, cst(row["start"].get("at")), (row["start"].get("session") or "")[:8], cell(row["start"].get("description"))]
                 for i, row, st in g["agents"][:30]]))
    if full:
        out.append(("Silent exits today (context, answered, dropped, faults)", ["msg", "verdict", "text", "note or quote"],
                    [[m["id"], row.get("kind") + (" FAULT" if row.get("fault") else ""), cell(m["text"] or "(image only)"),
                      cell(row.get("note") or row.get("quote") or row.get("missed_by"))] for m, row in silent_exits(state, now=now)]))
        out.append(("Asked and finished per day", ["day", "messages he typed", "tasks finished"],
                    [[d, a, f] for d, a, f in per_day(state, 14, now)]))
    return out


def view_block(state, now):
    """The tables of the brief as Markdown (no message text longer than 100 characters, secrets already removed)."""
    out = ["Generated %s Central from the task ledger (source: %s; do not edit between the markers)." % (
        to_central(now).strftime("%Y-%m-%d %H:%M"), ledger_path().replace("\\", "/")), ""]
    for title, columns, rows in tables(state, now):
        out.append("### %s (%d)" % (title, len(rows)))
        if rows:
            out += ["", "| " + " | ".join(columns) + " |", "|" + "---|" * len(columns)]
            for row in rows[:40]:
                out.append("| " + " | ".join(str(c) for c in row) + " |")
            if len(rows) > 40:
                out += ["", "%d more: `python -B tools/task_ledger.py list --missing`" % (len(rows) - 40)]
        out.append("")
    return "\n".join(out).rstrip("\n")


BOARD_CSS = ("body{font:15px/1.4 sans-serif;margin:8px;max-width:1100px}table{border-collapse:collapse;width:100%;margin:4px 0 14px}"
             "td,th{border:1px solid #bbb;padding:3px 5px;text-align:left;vertical-align:top;word-break:break-word}th{background:#eee}"
             "h1{font-size:19px}h2{font-size:16px;margin:12px 0 2px}.bad{color:#a00;font-weight:bold}")


def board_html(state, now, findings=None):
    """A plain page (no script) of the same tables, readable on a phone; written by the audit, so it needs no chat and no model."""
    esc = html.escape
    out = ["<!DOCTYPE html><html><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">",
           "<title>Task ledger</title><style>%s</style></head><body>" % BOARD_CSS,
           "<h1>Task ledger</h1><p>Generated %s Central (audit). %s</p>" % (to_central(now).strftime("%Y-%m-%d %H:%M"),
                                                                           esc(health_line(state, now)))]
    if findings:
        out.append("<h2>Audit findings (%d)</h2><table><tr><th>code</th><th>what</th></tr>" % len(findings))
        for f in findings[:80]:
            out.append("<tr><td class=\"bad\">%s</td><td>%s</td></tr>" % (esc(f["code"]), esc(cell(f["text"], 160))))
        out.append("</table>")
    for title, columns, rows in tables(state, now, full=True):
        out.append("<h2>%s (%d)</h2>" % (esc(title), len(rows)))
        if rows:
            out.append("<table><tr>%s</tr>" % "".join("<th>%s</th>" % esc(c) for c in columns))
            for row in rows[:60]:
                out.append("<tr>%s</tr>" % "".join("<td>%s</td>" % esc(str(c)) for c in row))
            out.append("</table>")
            if len(rows) > 60:
                out.append("<p>%d more rows: task_ledger.py list</p>" % (len(rows) - 60))
    out.append("</body></html>")
    return "\n".join(out)


def write_board(state, now, findings=None):
    atomic_write(os.path.join(data_dir(), "board.html"), board_html(state, now, findings).encode("utf-8"))


def render_view(state):
    """Write the view between the markers of open-tasks.md. Returns (ok, message). Without both markers it changes nothing."""
    path = view_path()
    raw = read_bytes(path)
    if raw is None:
        return False, "render: %s does not exist; nothing written" % path
    begin = BEGIN_MARK.search(raw)
    end = raw.find(END_MARK, begin.end()) if begin else -1
    if not begin or end < 0:
        return False, ("render: the markers `<!-- tasks:begin (generated by tools/task_ledger.py render; do not edit here) -->` and "
                       "`<!-- tasks:end -->` are not both in %s; nothing written" % path)
    newline = b"\r\n" if raw[begin.end():begin.end() + 2] == b"\r\n" else b"\n"
    body = view_block(state, now_utc()).encode("utf-8").replace(b"\n", newline)
    new = raw[:begin.end()] + newline + body + newline + raw[end:]
    if new != raw:
        atomic_write(path, new)
    return True, "render: %s updated (%d messages without a verdict, %d open tasks)" % (
        path, sum(1 for m in state.msgs.values() if not m["verdict"]),
        sum(1 for t in state.tasks.values() if t["state"] in LIVE_STATES))


def render_after_write(state, why):
    raw = read_bytes(view_path())
    if raw is not None and BEGIN_MARK.search(raw) and END_MARK in raw:
        try:
            render_view(state)
        except OSError as exc:
            sys.stderr.write("render failed: %s\n" % exc)


AFTER_WRITE.extend([backup_after_write, render_after_write])


# ------------------------------------------------------------------------------------------------------------------ audit

def finding(code, key, text, since=None):
    return {"code": code, "key": key, "text": text, "since": since}


def hooks_installed():
    """(have SessionStart, have Stop) in the start folder's settings.json: a command that runs task_ledger.py."""
    try:
        with open(settings_path(), encoding="utf-8") as fh:
            settings = json.load(fh)
    except (OSError, ValueError):
        return False, False

    def has(event, word):
        for block in (settings.get("hooks") or {}).get(event) or []:
            for hook in block.get("hooks") or []:
                command = hook.get("command") or ""
                if "task_ledger.py" in command and word in command:
                    return True
        return False
    return has("SessionStart", "session-start"), has("Stop", "'stop'") or has("Stop", " stop")


def git_lines(args, cwd=None):
    code, out, _ = git(args, cwd=cwd)
    return out.splitlines() if code == 0 and out else []


def stale_branches(state, now):
    """Findings for worktrees and unmerged local branches older than 5 days that no open task names."""
    found = []
    root = repo_root()
    text = " ".join(" ".join([t["title"], t["next"]] + [n["text"] for n in t["notes"]]) for t in state.tasks.values()
                    if t["state"] in LIVE_STATES).lower()
    trees, current = [], {}
    for line in git_lines(["worktree", "list", "--porcelain"], cwd=root) + [""]:
        if not line:
            if current:
                trees.append(current)
            current = {}
        elif line.startswith("worktree "):
            current["path"] = line[9:]
        elif line.startswith("branch "):
            current["branch"] = line[7:].replace("refs/heads/", "")
    main = os.path.normcase(os.path.abspath(trees[0]["path"])) if trees else None
    seen = set()
    for tree in trees:
        branch, path = tree.get("branch"), tree["path"]
        names = {os.path.basename(path).lower()} | ({branch.lower()} if branch else set())
        if branch:
            seen.add(branch)
        if os.path.normcase(os.path.abspath(path)) == main:
            continue
        ahead = [l for l in git_lines(["cherry", "origin/main", branch], cwd=root) if l.startswith("+")] if branch else []
        dirty = git_lines(["status", "--porcelain"], cwd=path)
        stamps = []
        code, out, _ = git(["log", "-1", "--format=%ct", "HEAD"], cwd=path)
        if code == 0 and out.isdigit():
            stamps.append(float(out))
        for row in dirty:
            try:
                stamps.append(os.path.getmtime(os.path.join(path, row[3:].strip().strip('"').split(" -> ")[-1])))
            except OSError:
                pass
        if not stamps:
            continue
        newest = dt.datetime.fromtimestamp(max(stamps), UTC)
        if (now - newest).total_seconds() < 5 * 86400 or any(n in text for n in names):
            continue
        what = "unmerged commits and uncommitted files" if ahead and dirty else "unmerged commits" if ahead else \
            "uncommitted files" if dirty else "merged and clean, not removed"
        found.append(finding("worktree-old", "worktree:%s" % os.path.basename(path),
                             "worktree %s (%s) has had no change for %s: %s; no open task names it" % (
                                 os.path.basename(path), branch or "detached", age_text((now - newest).total_seconds()), what),
                             iso(newest)))
    for row in git_lines(["for-each-ref", "--format=%(refname:short)", "refs/heads"], cwd=root):
        if row in seen or row in ("main", "master"):
            continue
        ahead = [l for l in git_lines(["cherry", "origin/main", row], cwd=root) if l.startswith("+")]
        if not ahead:
            continue
        code, out, _ = git(["log", "-1", "--format=%ct", row], cwd=root)
        if code != 0 or not out.isdigit():
            continue
        newest = dt.datetime.fromtimestamp(float(out), UTC)
        if (now - newest).total_seconds() >= 5 * 86400 and row.lower() not in text:
            found.append(finding("branch-old", "branch:%s" % row, "local branch %s has %d unmerged commit%s, last change %s ago; "
                                 "no open task names it" % (row, len(ahead), "" if len(ahead) == 1 else "s",
                                                            age_text((now - newest).total_seconds())), iso(newest)))
    return found


def newest_typed(now, days=3, tail=2 << 20):
    """The time of the newest message of his that the transcripts hold, read by a second, looser reader than sync: the tail of each
    recent file, any user row or attachment whose origin is human and that has text of his. None when there is none."""
    newest = None
    for _, path in adapter_files():
        try:
            size = os.path.getsize(path)
            if now.timestamp() - os.path.getmtime(path) > days * 86400:
                continue
            with open(path, "rb") as fh:
                fh.seek(max(0, size - tail))
                data = fh.read()
        except OSError:
            continue
        timers = set()                                  # prompts that CronCreate / ScheduleWakeup will send back: not his typing
        for raw in data.split(b"\n")[1 if size > tail else 0:]:     # the first line is cut only when the read began inside the file
            if b'"CronCreate"' in raw or b'"ScheduleWakeup"' in raw:
                try:
                    for block in blocks_of(((json.loads(raw) or {}).get("message") or {}).get("content")):
                        if block.get("name") in ("CronCreate", "ScheduleWakeup") and isinstance(block.get("input"), dict):
                            timers.add(digest(block["input"].get("prompt")))
                except (ValueError, AttributeError):
                    pass
                continue
            if b'"human"' not in raw:
                continue
            try:
                row = json.loads(raw)
            except ValueError:
                continue
            if not isinstance(row, dict) or row.get("isSidechain") or row.get("isMeta") or row.get("isCompactSummary"):
                continue
            if row.get("type") == "user":
                origin = row.get("origin") if isinstance(row.get("origin"), dict) else {}
                if origin.get("kind") != "human" and row.get("turnOrigin") != "human":
                    continue
                content = (row.get("message") or {}).get("content")
                if any(b.get("type") == "tool_result" for b in blocks_of(content)):
                    continue
            elif row.get("type") == "attachment" and isinstance(row.get("attachment"), dict):
                origin = row["attachment"].get("origin") if isinstance(row["attachment"].get("origin"), dict) else {}
                if origin.get("kind") != "human":
                    continue
                content = row["attachment"].get("prompt")
            else:
                continue
            text, images = human_text(content)
            if text and digest(text) in timers:
                continue
            when = parse_iso(row.get("timestamp"))
            if (text or images) and when and (newest is None or when > newest):
                newest = when
    return newest


def age_step(f, now):
    """0 under an hour, 1 under a day, 2 under 3 days, 3 beyond: an alarm is told again only when this changes."""
    since = parse_iso(f.get("since")) or now
    seconds = (now - since).total_seconds()
    return 0 if seconds < 3600 else 1 if seconds < 86400 else 2 if seconds < 3 * 86400 else 3


def restore_drill(wait=10.0):
    """Restore the backup copy that ensure_ledger restores from (backup/ledger.jsonl, and no other) into a temporary folder, read it
    back and compare it with the live ledger, both read under the lock. A new ledger with no event and an empty copy is fine.
    Writes restore-drill.json. Returns the result dict (ok, file, bytes, events, problem). A lock that stays taken: no result
    is written, the drill is repeated at the next audit."""
    result = {"at": iso(now_utc()), "ok": False, "file": "ledger.jsonl", "bytes": 0, "events": 0, "problem": ""}
    folder = backup_dir()
    try:
        with Lock(data_dir(), wait):
            copy, live = read_bytes(backup_ledger_path()), read_bytes(ledger_path())
    except LockTimeout:
        result["problem"] = "the ledger was locked for %.0f s: the drill is repeated at the next audit" % wait
        return result
    if copy is None:
        result["problem"] = "no backup copy in %s" % folder
    else:
        work = tempfile.mkdtemp(prefix="ledger-drill-")
        try:
            target = os.path.join(work, "restored.jsonl")
            with open(target, "wb") as dst:
                dst.write(copy)
            restored = read_bytes(target) or b""
            events, bad = parse_ledger_bytes(restored)
            result.update(bytes=len(restored), events=len(events))
            if bad:
                result["problem"] = "the copy has %d line%s that is not an event" % (len(bad), "" if len(bad) == 1 else "s")
            elif not events and live is not None and live.strip():
                result["problem"] = "the copy holds no event, and the live ledger does"
            elif live is not None and not live.startswith(restored):
                result["problem"] = "the copy is not the start of the live ledger"
            else:
                st = State()
                for ev in events:
                    st.apply(ev)
                result.update(ok=True, msgs=len(st.msgs), tasks=len(st.tasks))
        finally:
            shutil_rmtree(work)
    try:
        atomic_write(os.path.join(data_dir(), "restore-drill.json"), json.dumps(result, indent=1).encode("utf-8"))
    except OSError:
        pass
    return result


def shutil_rmtree(path):
    import shutil
    shutil.rmtree(path, ignore_errors=True)


def compute_findings(state, now, since_audit=None):
    found = []
    for m in state.msgs.values():
        when = parse_iso(m["at"])
        if not m["verdict"] and when and (now - when).total_seconds() > 2 * 3600:
            found.append(finding("msg-no-verdict", "msg:%s" % m["id"], "%s (%s) has had no verdict for %s" % (
                m["id"], cst(m["at"]), age_text((now - when).total_seconds())), m["at"]))
    newest_msg = max((parse_iso(m["at"]) for m in state.msgs.values() if m.get("src") != "note" and parse_iso(m["at"])), default=None)
    typed = newest_typed(now)
    if typed and (newest_msg is None or (typed - newest_msg).total_seconds() > 120):
        found.append(finding("input-gap", "input-gap", "the newest message he typed in the transcripts (%s) is newer than the newest "
                             "in the ledger (%s): the capture missed something" % (
                                 cst(iso(typed)), cst(iso(newest_msg)) if newest_msg else "none"), iso(typed)))
    for m in state.msgs.values():
        row = m["verdict"]
        when = parse_iso((row or {}).get("at"))
        if row and when and (now - when).total_seconds() < 3 * 86400 and count_requests(m["text"]) > covered_parts(m):
            found.append(finding("msg-parts", "parts:%s" % m["id"], "%s holds about %d requests but its verdict covers %d part%s" % (
                m["id"], count_requests(m["text"]), covered_parts(m), "" if covered_parts(m) == 1 else "s"), row.get("at")))
    programs = [t for t in state.tasks.values() if t.get("program") and is_open_work(t, now)]
    for prog in programs:
        for t in state.tasks.values():
            if _num(t["id"]) < _num(prog["id"]) and is_open_work(t, now) and t["p"] <= PROGRAM_PRIORITY \
                    and (now - (parse_iso(t.get("touched")) or now)).total_seconds() > 48 * 3600:
                found.append(finding("displaced", "displaced:%s" % t["id"], "%s P%d (%s) is older than the program %s and was not "
                                     "touched for %s: do it, park it or drop it" % (
                                         t["id"], t["p"], cell(t["title"], 50), prog["id"],
                                         age_text((now - parse_iso(t["touched"])).total_seconds())), t.get("touched")))
    first_start = first_session_start()
    for (session, uuid), c in state.compacts.items():
        when = parse_iso(c.get("at"))
        if when and first_start and (first_start - when).total_seconds() > 120:
            continue                                # before the hook was installed: no brief was possible
        if not when or (now - when).total_seconds() > 3 * 86400 or (now - when).total_seconds() < 120:
            continue
        seen = any(r.get("hook") == "session-start" and r.get("session") == session and r.get("result") not in ("error", "skipped")
                   and (parse_iso(r.get("at")) or now) >= when - dt.timedelta(seconds=5) for r in read_runs())
        if not seen:
            found.append(finding("compact-no-brief", "compact:%s" % (uuid or "")[:12], "chat %s was compacted %s and no run of the "
                                 "session-start hook followed: its context was lost without the brief" % (
                                     (session or "")[:8], cst(c.get("at"))), c.get("at")))
    try:
        with open(os.path.join(data_dir(), "restore-drill.json"), encoding="utf-8") as fh:
            drill = json.load(fh)
        if not drill.get("ok"):
            found.append(finding("restore-drill", "drill", "the restore drill failed: %s" % drill.get("problem"), drill.get("at")))
    except (OSError, ValueError):
        pass
    for t in state.tasks.values():
        if t["state"] == "dropped":
            continue
        if t["state"] == "done":
            closed = parse_iso(t.get("closed_at"))
            if closed and (now - closed).total_seconds() <= 30 * 86400:
                ok, _, _ = check_kind_proof(t.get("kind", "task"), t.get("proof"))      # the same check as close
                if not ok:
                    found.append(finding("proof-gone", "proof:%s" % t["id"], "%s (%s) is done, but its proof no longer resolves"
                                         % (t["id"], cell(t["title"], 60)), t.get("closed_at")))
            continue
        if t.get("parkings", 0) >= 3:
            found.append(finding("parked-3x", "parked3:%s" % t["id"], "%s (%s) was parked %d times: do it or drop it" % (
                t["id"], cell(t["title"], 60), t["parkings"]), t.get("touched")))
        if t.get("kind", "task") != "task" or is_parked(t, now):
            continue
        touched = parse_iso(t.get("touched")) or now
        if back_from_parking(t, now):
            returned = parse_until(t["until"])
            touched = max(touched, returned)
            if (now - touched).total_seconds() > 24 * 3600:
                found.append(finding("parking-expired", "back:%s" % t["id"], "%s (%s) came back from parking %s and nobody moved it" % (
                    t["id"], cell(t["title"], 60), cst(iso(returned))), iso(returned)))
                continue
        age = (now - touched).total_seconds()
        label = "%s P%d (%s)" % (t["id"], t["p"], cell(t["title"], 60))
        if is_overdue(t, now):
            found.append(finding("task-overdue", "overdue:%s" % t["id"], "%s is overdue (due %s)" % (label, t["due"]),
                                 iso(parse_due(t["due"]))))
        if t["state"] == "waiting-owner":
            if age > 14 * 86400:
                found.append(finding("waiting-owner-old", "waiting:%s" % t["id"], "%s has waited for him for %s" % (
                    label, age_text(age)), t.get("touched")))
        elif age > (72 * 3600 if t["p"] <= 1 else 14 * 86400):
            found.append(finding("task-stale", "stale:%s" % t["id"], "%s is %s and was not touched for %s" % (
                label, t["state"], age_text(age)), t.get("touched")))
        if not squash(t.get("next")):
            found.append(finding("task-no-next", "nonext:%s" % t["id"], "%s has no next step" % label, t.get("touched")))
    runs = read_runs()
    for ident, row, status in active_agents(state, now):
        if status == "UNKNOWN":
            found.append(finding("agent-unknown", "agent:%s" % ident[:16],
                                 "background %s %s started %s (chat %s) is UNKNOWN: no sign of life" % (
                                     row["start"].get("kind", "agent"), ident[:12], cst(row["start"].get("at")),
                                     (row["start"].get("session") or "")[:8]), row["start"].get("at")))
    have_start, have_stop = hooks_installed()
    if not have_start:
        found.append(finding("hook-missing", "hook:session-start", "the SessionStart hook is not in %s" % settings_path()))
    if not have_stop:
        found.append(finding("hook-missing", "hook:stop", "the Stop hook is not in %s" % settings_path()))
    recent = [r for r in runs if parse_iso(r.get("at")) and (since_audit is None or parse_iso(r["at"]) > since_audit)]
    errors = [r for r in recent if r.get("result") == "error"]
    escapes = [r for r in recent if r.get("result") == "escaped"]
    if errors:
        found.append(finding("hook-errors", "hook-errors", "%d hook run%s failed open since the last audit (last: %s)" % (
            len(errors), "" if len(errors) == 1 else "s", cell(errors[-1].get("detail"), 80)), errors[0].get("at")))
    if escapes:
        found.append(finding("hook-escapes", "hook-escapes", "the stop hook was let through %d time%s with messages still without a "
                             "verdict since the last audit" % (len(escapes), "" if len(escapes) == 1 else "s"), escapes[0].get("at")))
    for problem in integrity_report():
        found.append(finding("ledger-damage", "ledger:%s" % digest(problem)[:8], problem))
    try:
        with open(os.path.join(data_dir(), "repair-last.json"), encoding="utf-8") as fh:
            info = json.load(fh)
        when = parse_iso(info.get("at"))
        if when and (now - when).total_seconds() < 3 * 86400:
            found.append(finding("ledger-repaired", "repaired:%s" % info.get("at"), "the ledger was repaired %s: %s" % (
                cst(info.get("at")), cell(info.get("what"), 140)), info.get("at")))
    except (OSError, ValueError):
        pass
    found.extend(stale_branches(state, now))
    return found


def gh_run(args):
    try:
        done = subprocess.run(["gh"] + args, capture_output=True, encoding="utf-8", errors="replace", timeout=90,
                              stdin=subprocess.DEVNULL, cwd=repo_root(), creationflags=NO_WINDOW)
        # stdout is the answer (JSON, a URL); stderr is added only to a failure, where it says why
        return done.returncode, done.stdout.strip() if done.returncode == 0 else (done.stdout.strip() + " " + done.stderr.strip()).strip()
    except (OSError, subprocess.SubprocessError) as exc:
        return None, str(exc)


ISSUE_TITLE = "Task ledger: findings"


# What a finding says in a GitHub issue: the code, ids, rule names and redacted titles. A detail that can hold a local path, an error
# text, a proof or his words stays in the audit log on this PC.
PUBLIC_FIXED = {
    "hook-missing": "a hook of the task ledger is not in the settings file of the start folder",
    "hook-errors": "hook runs failed open since the last audit (the detail is in hook-runs.jsonl on the PC)",
    "sync-failed": "the sync failed (the detail is in audit.log on the PC)",
    "backup-failed": "the backup failed (the detail is in audit.log on the PC)",
    "ledger-damage": "the ledger or its backup shows damage (the detail is in audit.log on the PC)",
    "ledger-repaired": "the ledger was repaired (the detail is in repairs.log on the PC)",
    "restore-drill": "the restore drill failed (the detail is in restore-drill.json on the PC)",
}
PATH_RE = re.compile(r"(?:[A-Za-z]:[\\/]|\\\\|~[\\/]|/(?:Users|home)/)[^\s'\"`,;)]*")


def public_line(f):
    """The one line of a finding for a GitHub issue."""
    return "- `%s` %s" % (f["code"], PATH_RE.sub("<path>", redact(PUBLIC_FIXED.get(f["code"]) or f["text"])))


def sync_issue(findings, now, gh):
    """One issue, opened once when a finding is older than 24 h; a comment only when the set of findings changes, at most one a
    day. The text holds ids, times and task titles, never a message of his."""
    path = os.path.join(data_dir(), "audit-issue.json")
    try:
        with open(path, encoding="utf-8") as fh:
            info = json.load(fh)
    except (OSError, ValueError):
        info = {}
    keys = sorted("%s@%d" % (f["key"], age_step(f, now)) for f in findings)
    old = [f for f in findings if f.get("since") and (parse_iso(f["since"]) or now) < now - dt.timedelta(hours=24)]
    body = "\n".join(public_line(f) for f in findings[:60]) or "(no findings)"
    note = ""
    checked = parse_iso(info.get("checked"))
    if info.get("number") and findings and (not checked or (now - checked).total_seconds() >= 86400):
        code, out = gh(["issue", "view", str(info["number"]), "--json", "state"])      # he may have closed it
        if code == 0:
            info["checked"] = iso(now)
            try:
                if str(json.loads(out or "{}").get("state", "")).upper() == "CLOSED":
                    note = "issue #%s was closed; " % info.pop("number")
                    info.pop("keys", None)
            except ValueError:
                pass
    if not info.get("number"):
        if old:                                                  # no gh call at all while nothing is old enough to open an issue
            code, out = gh(["issue", "list", "--state", "open", "--search", '"%s" in:title' % ISSUE_TITLE, "--json", "number,title"])
            if code == 0:
                try:
                    for row in json.loads(out or "[]"):
                        if row.get("title") == ISSUE_TITLE:
                            info.update(number=row["number"], keys=keys, commented=iso(now), checked=iso(now))
                except ValueError:
                    pass
        if not info.get("number") and old:
            code, out = gh(["issue", "create", "--title", ISSUE_TITLE, "--body",
                            "The scheduled audit of the task ledger (tools/task_ledger.py audit) found:\n\n%s\n\nFindings older than "
                            "24 h opened this issue. Details: docs/reference/task-ledger.md." % body])
            m = re.search(r"/issues/(\d+)", out or "")
            if code == 0 and m:
                info.update(number=int(m.group(1)), keys=keys, commented=iso(now), checked=iso(now))
                note += "issue #%s opened" % m.group(1)
            else:
                note += "issue not opened: %s" % (out or "")[:80]
    elif keys != info.get("keys"):
        last = parse_iso(info.get("commented"))
        if not last or (now - last).total_seconds() >= 86400:
            code, out = gh(["issue", "comment", str(info["number"]), "--body", "The set of findings changed:\n\n%s" % body])
            if code == 0:
                info.update(keys=keys, commented=iso(now), checked=iso(now))
                note = "commented on issue #%s" % info["number"]
            else:
                note = "comment failed: %s" % (out or "")[:80]
        else:
            note = "the set changed; the one comment a day was already made"
    try:
        atomic_write(path, json.dumps(info).encode("utf-8"))
    except OSError:
        pass
    return note


def run_audit(issue=False, log=None, gh=None, do_sync=True):
    """The scheduled, independent check. Returns (findings, lines)."""
    now = now_utc()
    previous = last_audit() or {}
    since = parse_iso(previous.get("at"))
    problems = []
    if do_sync:
        try:
            sync()
        except Exception as exc:                                  # a sync that fails is itself a finding
            problems.append(finding("sync-failed", "sync-failed", "sync failed: %s: %s" % (type(exc).__name__, str(exc)[:120])))
    with Lock(data_dir()):
        ensure_ledger()
        state = replay()
        error = backup_now()
    try:
        with open(os.path.join(data_dir(), "restore-drill.json"), encoding="utf-8") as fh:
            last_drill = parse_iso(json.load(fh).get("at"))
    except (OSError, ValueError):
        last_drill = None
    if not last_drill or (now - last_drill).total_seconds() > 20 * 3600:
        restore_drill()
    if error:
        problems.append(finding("backup-failed", "backup-failed", "the backup failed: %s" % error[:120], iso(now)))
    findings = problems + compute_findings(state, now, since)
    first = dict(previous.get("first_seen") or {})
    for f in findings:
        if not f.get("since"):
            f["since"] = first.get(f["key"]) or iso(now)
    result = {"at": iso(now), "findings": findings, "first_seen": {f["key"]: f["since"] for f in findings}}
    os.makedirs(data_dir(), exist_ok=True)
    note = ""
    if issue:
        try:
            note = sync_issue(findings, now, gh or gh_run)
        except Exception as exc:
            note = "issue step failed: %s" % str(exc)[:100]
    result["issue"] = note
    atomic_write(os.path.join(data_dir(), "audit-last.json"), json.dumps(result, indent=1).encode("utf-8"))
    lines = ["audit %s: %d finding%s%s" % (cst(result["at"]), len(findings), "" if len(findings) == 1 else "s",
                                           "; " + note if note else "")]
    lines += ["  %s %s" % (f["code"], f["text"]) for f in findings]
    for target in (os.path.join(data_dir(), "audit.log"), log):
        if target:
            try:
                with open(target, "ab") as fh:
                    fh.write(("\n".join(lines) + "\n").encode("ascii", "replace"))
            except OSError:
                pass
    try:
        with Lock(data_dir(), 30.0):                              # the view and the board are written under the lock, like every write
            state = replay()
            render_after_write(state, "audit")
            write_board(state, now, findings)
    except OSError:                                               # (a LockTimeout is one): the next audit writes them
        pass
    return findings, lines


# ---------------------------------------------------------------------------------------------------------------- install

def hook_command(main, name):
    """The one-line command of a hook. A missing file, a syntax error or any other crash is caught by sys.excepthook: it writes an
    error row to hook-runs.jsonl and exits 0 (a broken hook never traps the chat, and the check outside the chat sees the row)."""
    row = ("{'hook':'%s','result':'error','detail':(t.__name__+': '+str(v))[:200],"
           "'at':time.strftime('%%Y-%%m-%%dT%%H:%%M:%%SZ',time.gmtime())}" % name)
    return ("C:/Python314/python.exe -B -c \"import os,sys,runpy,json,time;p='%s';d=os.environ.get('LEVI_TASKS','D:/LEVI-Data/tasks');"
            "sys.excepthook=lambda t,v,b:(os.makedirs(d,exist_ok=True),open(d+'/hook-runs.jsonl','a').write(json.dumps(%s)+chr(10)),"
            "os._exit(0));sys.argv=[p,'hook','%s'];runpy.run_path(p,run_name='__main__')\"" % (main, row, name))


def install_text():
    main = os.path.join(os.path.dirname(ROOT), "LEVI-Achaea", "tools", "task_ledger.py").replace("\\", "/")
    settings = {"hooks": {
        "SessionStart": [{"matcher": "startup|resume|clear|compact", "hooks": [
            {"type": "command", "command": hook_command(main, "session-start"), "timeout": 20}]}],
        "Stop": [{"hooks": [{"type": "command", "command": hook_command(main, "stop"), "timeout": 10}]}]}}
    main_tree = os.path.dirname(os.path.dirname(main)).replace("/", "\\")
    script = os.path.join(main_tree, "tools", "task_ledger.py")
    task = ("$a=New-ScheduledTaskAction -Execute 'C:\\Python314\\pythonw.exe' -Argument '-B \"%s\" audit --issue --exit0' "
            "-WorkingDirectory '%s'\n"
            "$t=New-ScheduledTaskTrigger -Once -At (Get-Date).Date -RepetitionInterval (New-TimeSpan -Minutes 30)\n"
            "$s=New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries "
            "-MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 10)\n"
            "Register-ScheduledTask -TaskName 'LEVI task ledger' -Action $a -Trigger $t -Settings $s -Force | Out-Null" % (script, main_tree))
    return ("Merge this into \"hooks\" of %s (this command changes nothing):\n%s\n\nRegister the 30-minute audit with PowerShell "
            "(run once from the MAIN checkout, or run `pwsh tools/register_task_ledger.ps1`, which checks the paths first; "
            "undo: `pwsh tools/register_task_ledger.ps1 -Unregister` or `Unregister-ScheduledTask -TaskName 'LEVI task ledger' "
            "-Confirm:$false`):\n%s\n\nThe paths name the MAIN checkout: fast-forward it after the merge."
            % (settings_path(), json.dumps(settings, indent=2), task))


# --------------------------------------------------------------------------------------------------------- the CLI

def out_line(text=""):
    sys.stdout.write(text + "\n")


def cmd_sync(args):
    result = sync(session=args.session, budget=args.budget)
    out_line("sync: %d files, %d changed, +%d messages%s, +%d agent events, %d without a verdict, %.2f s%s" % (
        result["files"], result["changed"], result["new"],
        " (%s-%s)" % (result["first"], result["last"]) if result["first"] else "", result["agents"], result["missing"],
        result["secs"], ", PARTIAL (budget used up; run again)" if result["partial"] else ""))
    return 0


def cmd_verdict(args):
    with Ledger() as led:
        ev = build_verdict(led.state, args.words, args.note, args.of, args.quote, args.parts, args.task, args.replaces, args.fault,
                           args.missed_by)
        led.append([ev])
        after_write(led.state, "verdict")
        warnings = parts_warning(led.state, ev["ids"])
    out_line("verdict %s: %s%s" % (",".join(ev["ids"][:6]) + ("..." if len(ev["ids"]) > 6 else ""), ev["kind"],
                                   " " + ev["value"] if ev["value"] else ""))
    for line in warnings:
        out_line(line)
    return 0


def cmd_add(args):
    with Ledger() as led:
        events = build_add(led.state, args.title, args.next, args.p, args.due,
                           args.sources.split(",") if args.sources else None, args.owner, kind=args.kind, program=args.program,
                           every=args.every, keep=args.keep, finish=args.finish, park=args.park)
        led.append(events)
        after_write(led.state, "add")
    out_line("%s added%s%s" % (events[0]["id"], " (verdict task on %s)" % ",".join(events[1]["ids"][:6])
                               if len(events) > 1 and events[1]["ev"] == "verdict" else "",
                               "; %d decision%s recorded" % (sum(1 for e in events if e["ev"] == "update"),
                                                             "" if sum(1 for e in events if e["ev"] == "update") == 1 else "s")
                               if any(e["ev"] == "update" for e in events) else ""))
    return 0


def cmd_update(args):
    with Ledger() as led:
        events = build_update(led.state, args.id.upper(), state=args.state, next=args.next, p=args.p, due=args.due, note=args.note,
                              title=args.title, owner=args.owner, program=args.program, keep=args.keep, finish=args.finish,
                              park=args.park)
        led.append(events)
        after_write(led.state, "update")
    out_line("%s updated: %s" % (args.id.upper(), ", ".join(sorted(events[0]["fields"])) or "note"))
    return 0


def cmd_park(args):
    with Ledger() as led:
        ev = build_park(led.state, args.id.upper(), args.until, args.waits, args.reason)
        led.append([ev])
        after_write(led.state, "park")
        count = led.state.tasks[args.id.upper()]["parkings"]
    out_line("%s parked until %s%s" % (args.id.upper(), args.until, " (parked %d times: decide, do or drop)" % count if count >= 2 else ""))
    return 0


def cmd_program(args):
    with Ledger() as led:
        events = build_program(led.state, args.id.upper(), args.before, args.keep, args.park)
        led.append(events)
        after_write(led.state, "program")
    out_line("%s is a program; %d decision%s recorded" % (args.id.upper(), len(events) - 1, "" if len(events) == 2 else "s"))
    return 0


def cmd_note(args):
    with Ledger() as led:
        ev = build_note(led.state, " ".join(args.text))
        led.append([ev])
        after_write(led.state, "note")
    out_line("%s noted (source note); it needs a verdict like any message" % ev["id"])
    return 0


def cmd_close(args):
    with Ledger() as led:
        events = build_close(led.state, args.id.upper(), args.proof)
        led.append(events)
        after_write(led.state, "close")
    out_line("%s closed; proof: %s%s" % (args.id.upper(), events[0]["check"], "; next %s opened (every %s)" % (
        events[1]["id"], events[1]["every"]) if len(events) > 1 else ""))
    return 0


def cmd_drop(args):
    with Ledger() as led:
        ev = build_drop(led.state, args.id.upper(), args.reason)
        led.append([ev])
        after_write(led.state, "drop")
    out_line("%s dropped" % args.id.upper())
    return 0


def cmd_list(args):
    state = safe_replay()
    now = now_utc()
    if args.missing:
        rows = [m for m in state.msgs.values() if not m["verdict"] and (not args.session or m.get("session") == args.session)]
        rows.sort(key=lambda m: m["at"])
        for m in rows:
            out_line(fmt_msg(m))
        out_line("%d message%s without a verdict" % (len(rows), "" if len(rows) == 1 else "s"))
        return 0
    tasks = [t for t in state.tasks.values() if args.all or t["state"] in LIVE_STATES]
    tasks.sort(key=lambda t: task_sort_key(t, now))
    for t in tasks:
        out_line(fmt_task(t, now))
    out_line("%d task%s; %d message%s without a verdict" % (
        len(tasks), "" if len(tasks) == 1 else "s", sum(1 for m in state.msgs.values() if not m["verdict"]),
        "" if sum(1 for m in state.msgs.values() if not m["verdict"]) == 1 else "s"))
    return 0


def cmd_show(args):
    state = safe_replay()
    ident = args.id.upper()
    if ident in state.tasks:
        t = state.tasks[ident]
        for key in ("id", "title", "state", "p", "owner", "due", "next", "from", "created", "touched", "proof", "closed_at",
                    "reason"):
            out_line("%s: %s" % (key, t.get(key)))
        for note in t["notes"]:
            out_line("note %s: %s" % (cst(note["at"]), note["text"]))
        return 0
    if ident in state.msgs:
        m = state.msgs[ident]
        for key in ("id", "session", "line", "at", "images", "src", "len"):
            out_line("%s: %s" % (key, m.get(key)))
        out_line("verdict: %s" % (json.dumps(m["verdict"]) if m["verdict"] else "NONE"))
        out_line("text: %s" % m["text"])
        return 0
    raise Refusal("%s does not exist" % args.id)


def cmd_find(args):
    state = safe_replay()
    words = [w.lower() for w in args.words]
    found = 0
    for m in state.msgs.values():
        if all(w in m["text"].lower() for w in words):
            out_line("%s %s" % (fmt_msg(m, 120), "[%s]" % m["verdict"]["kind"] if m["verdict"] else "[NO VERDICT]"))
            found += 1
    for t in state.tasks.values():
        hay = " ".join([t["title"], t["next"]] + [n["text"] for n in t["notes"]]).lower()
        if all(w in hay for w in words):
            out_line(fmt_task(t, now_utc()))
            found += 1
    out_line("%d match%s" % (found, "" if found == 1 else "es"))
    return 0 if found else 1


def cmd_brief(args):
    state = safe_replay()
    out_line(build_brief(state, args.session, args.cap))
    return 0


def cmd_import(args):
    """All or nothing: every row is built against an in-memory state, and only if all pass are the events written."""
    try:
        with open(args.file, encoding="utf-8") as fh:
            rows = [(n, json.loads(line)) for n, line in enumerate(fh, 1) if line.strip()]
    except (OSError, ValueError) as exc:
        raise Refusal("import: the file cannot be read as JSONL (%s)" % exc)
    with Ledger() as led:
        scratch = replay()                      # a second replay: the rows are built against it, never against the real state
        events, refs, errors = [], {}, []
        for number, row in rows:
            try:
                made = import_row(scratch, row, refs)
            except Refusal as exc:
                errors.append("row %d: %s" % (number, exc))
                continue
            except (KeyError, TypeError, AttributeError) as exc:
                errors.append("row %d: bad shape (%s)" % (number, exc))
                continue
            stamp = iso(now_utc())
            for ev in made:
                ev["at"] = stamp
                scratch.apply(ev)
            events.extend(made)
        if errors:
            for line in errors[:20]:
                out_line(line)
            out_line("import refused: %d row%s failed; nothing was written" % (len(errors), "" if len(errors) == 1 else "s"))
            return 1
        led.append(events)
        after_write(led.state, "import")
    out_line("import: %d rows, %d events written" % (len(rows), len(events)))
    return 0


def import_row(state, row, refs):
    cmd = row.get("cmd")
    if cmd == "verdict":
        words = str(row.get("ids", "")).split() + [row.get("kind", "")] + str(row.get("value") or "").split()
        words = [refs.get(w[1:], w) if w.startswith("@") else w for w in words]
        return [build_verdict(state, words, row.get("note", ""), row.get("of"), row.get("quote"), row.get("parts"),
                              row.get("tasks"), row.get("replaces"), bool(row.get("fault")), row.get("missed_by"))]
    if cmd in ("task", "add"):
        events = build_add(state, row.get("title"), row.get("next"), row.get("p", 2), row.get("due"),
                           [s for s in str(row.get("from", "")).replace(" ", ",").split(",") if s], row.get("owner", "claude"),
                           kind=row.get("kind", "task"), program=bool(row.get("program")), every=row.get("every"),
                           keep=row.get("keep"), finish=row.get("finish"), park=row.get("park"))
        if row.get("ref"):
            refs[row["ref"]] = events[0]["id"]
        return events
    if cmd == "update":
        return build_update(state, refs.get(row["id"][1:], row["id"]) if row["id"].startswith("@") else row["id"],
                            **{k: row.get(k) for k in ("state", "next", "p", "due", "note", "title", "owner")})
    if cmd == "close":
        return build_close(state, row["id"], row.get("proof"))
    if cmd == "drop":
        return [build_drop(state, row["id"], row.get("reason"))]
    raise Refusal("unknown cmd %r" % cmd)


def cmd_render(args):
    ok, message = render_view(safe_replay())
    out_line(message)
    return 0 if ok else 1


def cmd_audit(args):
    findings, lines = run_audit(issue=args.issue, log=args.log)
    for line in lines:
        out_line(line)
    return 0 if args.exit0 or not findings else 1


def cmd_verdicts(args):
    state = safe_replay()
    if not args.review:
        raise Refusal("verdicts: only --review exists (the silent exits of a day for a second reader)")
    rows = silent_exits(state, args.day)
    for m, row in rows:
        out_line("%s %s%s %s | %s%s" % (m["id"], row.get("kind"), " FAULT(missed by %s)" % row.get("missed_by") if row.get("fault") else "",
                                        cst(row.get("at")), clip(m["text"] or "(image only)", 100),
                                        " | note: %s" % clip(row["note"], 100) if row.get("note") else "")
                 + (" | quote: %s" % clip(row["quote"], 100) if row.get("quote") else "")
                 + (" | reason: %s" % clip(row["value"], 100) if row.get("kind") == "dropped" and row.get("value") else ""))
    out_line("%d silent exit%s on %s (context, answered, dropped, faults)" % (len(rows), "" if len(rows) == 1 else "s",
                                                                           args.day or to_central(now_utc()).strftime("%Y-%m-%d")))
    return 0


def cmd_status(args):
    """One line for a tool without hooks (the pre-push hook): messages without a verdict, overdue tasks, tasks back from parking."""
    state = safe_replay()
    now = now_utc()
    missing = sum(1 for m in state.msgs.values() if not m["verdict"])
    overdue = sum(1 for t in state.tasks.values() if is_overdue(t, now))
    back = sum(1 for t in state.tasks.values() if back_from_parking(t, now))
    out_line("task ledger: %d message%s without a verdict, %d overdue task%s, %d back from parking%s" % (
        missing, "" if missing == 1 else "s", overdue, "" if overdue == 1 else "s", back,
        "" if not (missing or overdue or back) else " (run: %s -B %s brief)" % (PYTHON, SELF)))
    return 0


def cmd_board(args):
    now = now_utc()
    write_board(safe_replay(), now, (last_audit() or {}).get("findings"))
    out_line("board written: %s" % os.path.join(data_dir(), "board.html").replace("\\", "/"))
    return 0


def cmd_restore_drill(args):
    result = restore_drill()
    out_line("restore drill: %s (%s, %d bytes, %d events%s)" % (
        "OK" if result["ok"] else "FAILED: " + result["problem"], result["file"], result["bytes"], result["events"],
        ", %d messages, %d tasks" % (result["msgs"], result["tasks"]) if result["ok"] else ""))
    return 0 if result["ok"] else 1


def cmd_repair(args):
    with Lock(data_dir()):
        did = ensure_ledger()
        if args.accept:
            error = backup_now(force=True)
            out_line("backup replaced by the ledger as it is" if not error else "backup NOT replaced: " + error)
        problems = integrity_report()
    for text in did:
        out_line("repaired: " + text)
    for text in problems:
        out_line("problem: " + text)
    if not did and not problems:
        out_line("the ledger is whole and its backup is the start of it")
    return 1 if did or problems else 0


def cmd_install(args):
    out_line(install_text())
    return 0


def cmd_hook(args):
    return run_hook(args.name, hook_payload(), sys.stdout)


def make_parser():
    ap = argparse.ArgumentParser(prog="task_ledger.py", description="the task ledger (docs/reference/task-ledger.md)")
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("sync")
    p.add_argument("--session")
    p.add_argument("--budget", type=float)
    p.set_defaults(fn=cmd_sync)
    p = sub.add_parser("verdict")
    p.add_argument("words", nargs="+")
    p.add_argument("--note", default="")
    p.add_argument("--of")
    p.add_argument("--quote", help="for dropped: words that really occur in one of his messages")
    p.add_argument("--parts", help="how many requests the message held")
    p.add_argument("--task", action="append", help="for task: one more task of this message (repeat)")
    p.add_argument("--replaces", help="for rule: the rule it replaces, or none")
    p.add_argument("--fault", action="store_true", help="a miss of ours: needs --missed-by")
    p.add_argument("--missed-by", dest="missed_by", help="the check that should have caught the fault")
    p.set_defaults(fn=cmd_verdict)
    p = sub.add_parser("add")
    p.add_argument("title")
    p.add_argument("--next", required=False, default="")
    p.add_argument("--p", type=int, default=2)
    p.add_argument("--due")
    p.add_argument("--from", dest="sources")
    p.add_argument("--owner", default="claude")
    p.add_argument("--kind", default="task", choices=TASK_KINDS)
    p.add_argument("--program", action="store_true", help="a large push: every older open P0-P2 task needs a decision first")
    p.add_argument("--every", help="repeats: 7d opens the next one when this is closed")
    for flag in ("keep", "finish", "park"):
        p.add_argument("--" + flag)
    p.set_defaults(fn=cmd_add)
    p = sub.add_parser("update")
    p.add_argument("id")
    for flag in ("state", "next", "p", "due", "note", "title", "owner", "keep", "finish", "park"):
        p.add_argument("--" + flag)
    p.add_argument("--program", action="store_true")
    p.set_defaults(fn=cmd_update)
    p = sub.add_parser("park")
    p.add_argument("id")
    p.add_argument("--until", required=True)
    p.add_argument("--waits", required=True)
    p.add_argument("--reason")
    p.set_defaults(fn=cmd_park)
    p = sub.add_parser("program")
    p.add_argument("id")
    p.add_argument("--before", help="older tasks that finish first (comma list)")
    p.add_argument("--keep")
    p.add_argument("--park", help="T3=2026-12-20,T4=2026-12-22")
    p.set_defaults(fn=cmd_program)
    p = sub.add_parser("note")
    p.add_argument("text", nargs="+")
    p.set_defaults(fn=cmd_note)
    p = sub.add_parser("close")
    p.add_argument("id")
    p.add_argument("--proof", required=True)
    p.set_defaults(fn=cmd_close)
    p = sub.add_parser("drop")
    p.add_argument("id")
    p.add_argument("--reason", required=True)
    p.set_defaults(fn=cmd_drop)
    p = sub.add_parser("list")
    p.add_argument("--all", action="store_true")
    p.add_argument("--missing", action="store_true")
    p.add_argument("--session")
    p.set_defaults(fn=cmd_list)
    p = sub.add_parser("show")
    p.add_argument("id")
    p.set_defaults(fn=cmd_show)
    p = sub.add_parser("find")
    p.add_argument("words", nargs="+")
    p.set_defaults(fn=cmd_find)
    p = sub.add_parser("brief")
    p.add_argument("--session")
    p.add_argument("--cap", type=int, default=9000)
    p.set_defaults(fn=cmd_brief)
    p = sub.add_parser("import")
    p.add_argument("file")
    p.set_defaults(fn=cmd_import)
    p = sub.add_parser("render")
    p.set_defaults(fn=cmd_render)
    p = sub.add_parser("audit")
    p.add_argument("--issue", action="store_true")
    p.add_argument("--log")
    p.add_argument("--exit0", action="store_true", help="exit 0 when the audit ran (the findings are in audit-last.json and the issue)")
    p.set_defaults(fn=cmd_audit)
    p = sub.add_parser("verdicts")
    p.add_argument("--review", action="store_true")
    p.add_argument("--day", help="YYYY-MM-DD (Central); today by default")
    p.set_defaults(fn=cmd_verdicts)
    p = sub.add_parser("status")
    p.set_defaults(fn=cmd_status)
    p = sub.add_parser("board")
    p.set_defaults(fn=cmd_board)
    p = sub.add_parser("restore-drill")
    p.set_defaults(fn=cmd_restore_drill)
    p = sub.add_parser("repair")
    p.add_argument("--accept", action="store_true", help="take the ledger as it is: it replaces the backup")
    p.set_defaults(fn=cmd_repair)
    p = sub.add_parser("install")
    p.set_defaults(fn=cmd_install)
    p = sub.add_parser("hook")
    p.add_argument("name", choices=("session-start", "stop"))
    p.set_defaults(fn=cmd_hook)
    return ap


COMMANDS = {}


def main(argv=None):
    if sys.stdout is None:                                      # pythonw.exe has no console
        sys.stdout = open(os.devnull, "w")
    if sys.stderr is None:
        sys.stderr = open(os.devnull, "w")
    args = make_parser().parse_args(argv)
    try:
        return args.fn(args)
    except Refusal as exc:
        sys.stdout.write("REFUSED: %s\n" % exc)
        return 1
    except OSError as exc:
        sys.stdout.write("CANNOT RUN: %s\n" % exc)
        return 2


if __name__ == "__main__":
    sys.exit(main())
