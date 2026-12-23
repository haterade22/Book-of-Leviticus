"""Fault detectors, the flag pickup, the hand-off to the PM session and the weekly outcome check of the wade analysis.

Run by tools/wade_report.py `auto` (the Windows task "LEVI wade analysis", every 15 minutes). The charter is docs/goals.md; the
design and the false-positive notes of each detector are in .claude/projects/mnemosyne/10-wade-log.md ("Faults").

A FAULT is a record `.wades/faults/<id>.md` (id = date_time_kind), written ONCE per occurrence, with the evidence lines (file and line)
and the time. Five detectors read what the client wrote (the wade database and the decision logs of the profile):

    boon-screen     boon offers 0 while claims > 0 in a wade (the screen trigger missed)
    explorer-stop   "[explore] off (<reason>)" in the middle of a ripple, no death in the next minute
    hand-move       a room change with the explorer on and no explorer or swarm row within MOVE_WINDOW s before it (3 in 2 minutes)
    armour-swap     "[Armour]: Basher disabled -- swapping to ..." inside a wade (the swap pries the paragons out in the tower)
    downtime        a wade whose median seconds outside combat per ripple is 50% above the median of the 7 days before it

THE SETTING `wade_report.py faults on|off|report` (state.json "faults", default `report`):
    report  write the record and post it to the PM session; never start a fix (the first week)
    on      the same, and the fault becomes a row of `deaths` that says fix "wanted", like a death (wade_death.fix_next makes the fix)
    off     no detector runs. A FLAG (levi flag) is always picked up: the maintainer asked for it.

A flag is `<profile>/wades/flags/<YYYY-MM-DD_HHMMSS>.txt`: line 1 `LEVI FLAG v1`, `key: value` lines, `--- last 200 lines ---`, console lines.
It becomes `.wades/faults/<stem>_flag.md` with the note, the header and the last 40 lines.

THE HAND-OFF posts one line for each new record, and for each new death fix branch, to the PM mailbox (MAILBOX). The sent-list is
state.json "posted": {key: {ok, tries, at, last}}. A refused or missing mailbox is tried again at the next run, three times at most.

THE EXCLUSION LIST `wade_report.py faults exclude <id> <reason...>` / `faults include <id>` (state.json "faults_excluded", a list of
{id, reason, at}; assurance F3, 2026-12-14): only a flag (`*_flag`) can be excluded, with a reason, and each change is a line of auto.log.
The record stays on disk as evidence; the weekly counts, the hours to a release, the hand-off and the hand-off judge of
tools/check_processes.py skip it, and the weekly page and the judge print how many are excluded.

THE WEEKLY CHECK writes `.wades/weekly/<date>.md` every 7 days: the measures of docs/goals.md against the 7 days before.
UNKNOWN stays UNKNOWN: a measure without data is never 0.
"""
import bisect
import collections
import datetime
import glob
import json
import math
import os
import re
import sqlite3
import statistics
import subprocess
import sys
import time

import decision_import as di
import wade_death
from wade_death import plain, state_load, state_set, write_file

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MAILBOX = "E:/TAOM-handover/pm/mailbox.py"
MAILBOX_FROM, MAILBOX_TO = "LEVI wade analysis", "PM Achaea"
# mailbox.py accepts a fixed list of types and has no FAULT. RESULT is the one that needs an "Evidence:" part, which a fault has.
MAILBOX_TYPE = "RESULT"
POST_TRIES = 3                 # a post that the mailbox refuses is tried again at the next run, this many times
POSTS_PER_RUN = 3              # a mailbox that hangs costs POST_TIMEOUT s for each, with the run lock held
POST_TIMEOUT = 45
MODES = ("report", "on", "off")
KINDS = ("boon-screen", "explorer-stop", "explorer-stall", "hand-move", "armour-swap", "downtime")

MOVE_WINDOW = 8.0              # seconds: an explorer or swarm row at most this long before a room change explains it
MOVE_GAP = 10.0                # two D rows further apart than this say nothing about one move
MOVE_CLUSTER = (3, 120.0)      # this many unexplained room changes in this many seconds make one fault
ECHO_SILENCE = 60.0            # no E row for this long while D rows go on: the echo log stopped (ECHO_DAY_CAP); the explorer state is unknown
# An echo that means the explorer or the swarm code moved us (008_Explorer.lua, 009_Swarm_Tactics.lua). A refusal or a warning is not one.
MOVER = re.compile(r"\[explore\] (?:room clear -> moving|slipped on the ice|.*\bescape move (?:queued|fired|refused)|.*\bHIT AND RUN|"
                   r".*\bhit and run|\[swarm\] (?:reset|room done|fully recovered|in the funnel room|pull))")
MOVER_SYS = ("swarm", "kite", "explore")        # decision rows of the systems that move us
STALL = 180.0                  # seconds with the explorer on, inside a ripple, and no D row and no mover echo; the longest gap in 40,000 rows of 4 clean logs was 162 s
NORMAL_OFF = ("nowhere left to patrol", "nothing left", "slain", "left Mnemosyne")      # the reasons that end a ripple or a climb
STOP_MARGIN = 3.0              # an explorer stop this close to the end of its ripple belongs to that end
DEATH_AFTER = 60.0             # a death this soon after a stop explains it
DOWNTIME_FACTOR = 1.5          # 50% above the 7-day median
DOWNTIME_MIN_RIPPLES, DOWNTIME_MIN_BASE = 5, 20
OFFER_MIN_SEC = 600            # a wade shorter than this can hold a claim before its first screen
PER_KIND_RUN = 3               # records of one kind written in one run; the rest are counted in auto.log
FLAG_AGE = 10                  # a flag file younger than this is still written by the client
FLAG_TAIL = 40
WEEK = 7 * 86400
TOWER_GAP = 900.0              # two ripples of one wade this far apart or less: the gap is the boon screen; more is a pause outside the tower

RISK = {
    "boon-screen": "LOW: a claim is a boon taken (`boons` how = claim), and every screen records its offers; both zero for 10+ minutes of a wade is a real miss. "
                   "A combo grant has no screen and is not a claim.",
    "explorer-stop": "LOW-MEDIUM: only a stop with a reason that the code does not know. The maintainer's own `(stopped)` (`mnem explore off`, a toggle) is "
                     "excluded, and so are a stop in the last 3 s of a ripple, a death in the next 60 s and the normal reasons.",
    "explorer-stall": "MEDIUM, INFERRED: the explorer is on, its ripple has 180+ s left, and for 180 s there is no decision row and no explorer or swarm "
                      "echo. A real stall (sweptPause, a dead end, a pause) prints no `off`. The longest gap in four clean logs was 162 s, so 180 s "
                      "never fired there; it has also never been seen firing on a real stall: UNVERIFIED. A maintainer who walks away mid-ripple reads as one.",
    "hand-move": "MEDIUM-HIGH: a room change is seen only as a changed room= in two D rows at most 10 s apart; a move that the explorer sent "
                 "more than 8 s before it landed (a long balance wait) reads as by hand. Only an echo that means a move (MOVER) or a swarm, kite or explore "
                 "row explains a change; a refusal does not. The explorer state is reset at each log header and when the E rows stop. 3 in 2 minutes are needed. Measured on the real "
                 "logs: a 2 s window flagged 55 of 700 moves of one clean log, 8 s flagged 0 of 700 (2026-12-14) and 7-8 of 500-900 in two "
                 "older logs. A hand move right after an explorer row is missed.",
    "armour-swap": "LOW after v4.7.665 (the swap is held in the tower); before it the line came at every ripple end (48 in the log of "
                   "2026-12-14), so a client older than v4.7.665 gives one fault for each ripple. The tower is the span of the ripples (a gap "
                   "between two ripples of at most 15 minutes counts as the boon screen; a longer one is a pause outside), less the last 5 s.",
    "downtime": "MEDIUM, INFERRED. Downtime is ripple seconds minus combat seconds (bashStats.combatTime): it includes the boon screen, "
                "healing, the walk and a pause of the maintainer. Only a finished wade (end_reason not open) of 5+ ripples is judged, each ripple "
                "against the 7-day median of the SAME class and the same band of 10 ripples (5+ ripples in the band, 20+ in all).",
}


# --------------------------------------------------------------------------- small things
def stamp(t):
    return time.strftime("%Y-%m-%d_%H%M%S", time.localtime(t))


def iso(t):
    return time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(t))


def faults_dir(out):
    return os.path.join(out, "faults")


def excluded_rows(state):
    """The rows {id, reason, at} of state.json "faults_excluded" (a bare id string is read as a row with no reason)."""
    rows = state.get("faults_excluded") or []
    if not isinstance(rows, list):
        return []
    out = []
    for r in rows:
        if isinstance(r, dict) and isinstance(r.get("id"), str):
            out.append(r)
        elif isinstance(r, str):
            out.append({"id": r, "reason": "", "at": None})
    return out


def excluded(state):
    """The fault ids that `faults exclude` took out of the counts and the hand-off."""
    return {r["id"] for r in excluded_rows(state)}


def set_excluded(out, fid, on, reason="", now=None):
    """Add (on, with a reason) or remove a flag id; the caller holds the run Lock. Each change is a line of auto.log.
    Returns the sorted ids."""
    if on and not fid.endswith("_flag"):
        raise ValueError("only a flag (an id that ends in _flag) can be excluded: %s" % fid)
    if on and not reason.strip():
        raise ValueError("an exclusion needs a reason")
    rows = [r for r in excluded_rows(state_load(out)) if r["id"] != fid]
    if on:
        rows.append({"id": fid, "reason": reason.strip(), "at": now if now is not None else time.time()})
    rows.sort(key=lambda r: r["id"])
    state_set(out, faults_excluded=rows)
    log(out, ("excluded %s from the counts and the hand-off: %s" % (fid, reason.strip())) if on else ("%s is counted again" % fid))
    return [r["id"] for r in rows]


def mode(state):
    m = state.get("faults", "report")
    return m if m in MODES else "report"


def log(out, text):
    """A line of auto.log, also from a run whose output is thrown away (the `fresh` run of wade_report)."""
    try:
        with open(os.path.join(out, "auto.log"), "a", encoding="utf-8") as f:
            f.write("faults: %s\n" % plain(text, 400))
    except OSError:
        pass


def median(xs):
    return statistics.median(xs) if xs else None


def p90(xs):
    if not xs:
        return None
    xs = sorted(xs)
    return xs[min(len(xs) - 1, math.ceil(0.9 * len(xs)) - 1)]


# --------------------------------------------------------------------------- what the client wrote
Ev = collections.namedtuple("Ev", "t kind text path line sys room")
Ctx = collections.namedtuple("Ctx", "wades ripples deaths")
# wades: [(id, started, ended or None)], ripples: [(wade, ripple, started, end, done)], deaths: [t]
ROOM = re.compile(r"\broom=(\d+)")


def read_events(paths):
    """The D and E rows of decision logs as Ev(t = epoch, ...), with the file and line. A row before the first header of a file is
    skipped: 034 writes the old day's rows there. The date is the header's; a time that drops by more than an hour is the next day."""
    out = []
    for path in sorted(paths):
        day0, prev, day, last_e = None, None, 0, ""
        try:
            f = open(path, encoding="utf-8", errors="replace")
        except OSError:
            continue
        with f:
            for n, raw in enumerate(f, 1):
                line = raw.rstrip("\n")
                if line.startswith("# LEVI decision log"):
                    m = di.HEADER.match(line)
                    if m:
                        try:
                            day0, prev, day = time.mktime(time.strptime(m.group(2).split()[0], "%Y-%m-%d")), None, 0
                        except (ValueError, OverflowError, OSError):
                            day0 = None
                            continue
                        out.append(Ev(time.mktime(time.strptime(m.group(2), "%Y-%m-%d %H:%M:%S")), "H", line, path, n, "", None))      # a new log: the explorer state of the old one does not carry over
                        last_e = ""
                    continue
                m = di.ROW.match(line)
                if not m or day0 is None:
                    continue
                h, mi, s, ms, kind, text = m.groups()
                if kind not in ("D", "E", "e"):
                    continue
                sec = di.seconds(h, mi, s, ms)
                if prev is not None and sec < prev - 3600:
                    day += 1
                prev = sec
                system, room = "", None
                if kind == "E":
                    last_e = text
                elif kind == "e":
                    text = last_e                  # `e x6 0.0s`: the E row before it, repeated
                if kind == "D":
                    parts = text.split(" ", 2)
                    system = parts[1] if len(parts) > 1 else ""
                    r = ROOM.search(text)
                    room = r.group(1) if r else None
                out.append(Ev(day0 + day * 86400 + sec, kind, text, path, n, system, room))
    return out                           # file by file, each in time order: two logs of one hour (two classes) are not mixed


def load_ctx(db_path):
    con = sqlite3.connect(db_path)
    try:
        wades = [(r[0], r[1], r[2]) for r in con.execute("select id, started, ended from wades where source = 'log' order by started")]
        ripples = [(r[0], r[1], r[2], (r[2] or 0) + (r[3] or 0), r[4]) for r in
                   con.execute("select wade, ripple, started, sec, done from ripples where started is not null order by started")]
        deaths = [r[0] for r in con.execute("select t from deaths where t is not null order by t")]
    finally:
        con.close()
    return Ctx(wades, ripples, deaths)


def wade_at(ctx, t, margin=0.0):
    """The wade whose window holds t (its end less `margin`), or None."""
    for w, a, b in ctx.wades:
        if a is not None and a <= t < (b if b is not None else float("inf")) - margin:
            return w
    return None


def ripple_at(ctx, t):
    """The ripple with the latest start <= t of the wade at t: (wade, ripple, started, end, done) or None."""
    w = wade_at(ctx, t)
    if w is None:
        return None
    best = None
    for r in ctx.ripples:
        if r[0] == w and r[2] <= t and (best is None or r[2] > best[2]):
            best = r
    return best


# --------------------------------------------------------------------------- the detectors
def fault(kind, t, title, evidence, inferred=False, summary=None):
    return {"id": "%s_%s" % (stamp(t), kind), "kind": kind, "t": t, "title": title, "evidence": evidence,
            "inferred": inferred, "summary": summary or title}


def ev_line(e):
    return {"path": e.path, "line": e.line, "text": "%s %s" % (iso(e.t)[11:], e.text)}


def detect_boon_screens(db_path, since, now):
    """Boon offers 0 while claims > 0 (boons how = claim) in a wade of 10+ minutes that was written since `since`."""
    con = sqlite3.connect(db_path)
    try:
        rows = con.execute(
            "select w.id, w.started, w.ended, w.version, (select count(*) from boons b where b.wade = w.id and b.how = 'claim'), "
            "(select count(*) from offers o where o.wade = w.id) from wades w where w.source = 'log'").fetchall()
    finally:
        con.close()
    out = []
    for wid, started, ended, version, claims, offers in rows:
        if not started or (ended or now) <= since or claims <= 0 or offers > 0 or (ended or now) - started < OFFER_MIN_SEC:
            continue
        out.append(fault("boon-screen", started, "%d boon claims and no offer screen in the wade of %s (client v%s)" % (claims, iso(started), version),
                         [{"path": db_path, "line": 0, "text": "wades.id=%s: boons how=claim %d, offers=0 (the table counts, not a log line)" % (wid, claims)}]))
    return out


def detect_explorer_stops(events, ctx, since):
    """`[explore] off (<reason>)` with a reason that is not normal and not the maintainer's own `stopped`, in the middle of a ripple."""
    out = []
    for i, e in enumerate(events):
        if e.kind != "E" or e.t <= since:
            continue
        m = re.search(r"\[explore\] off \((.+?)\)", e.text)
        if not m or m.group(1) in NORMAL_OFF or m.group(1) == "stopped":
            continue
        r = ripple_at(ctx, e.t)
        if r is None or e.t >= r[3] - STOP_MARGIN or any(0 <= d - e.t <= DEATH_AFTER for d in ctx.deaths):
            continue
        again = next((x for x in events[i + 1:i + 80] if x.kind == "E" and "[explore] ON" in x.text and x.t - e.t <= 30), None)
        title = "the explorer stopped (%s) in ripple %s with %.0f s of it left" % (m.group(1), r[1], r[3] - e.t)
        title += "; it was switched on again %.1f s later" % (again.t - e.t) if again else "; it stayed off"
        out.append(fault("explorer-stop", e.t, title, [ev_line(e)] + ([ev_line(again)] if again else [])))
    return out


def is_activity(e):
    return e.kind == "D" or (e.kind in ("E", "e") and bool(MOVER.search(e.text)))


def detect_explorer_stalls(events, ctx, since):
    """The explorer is on, its ripple has STALL s or more left, and for STALL s there is no decision row and no mover echo. INFERRED.
    A real stall (sweptPause, dead end, paused) prints no `off`. The maintainer's own `off` ends the watch."""
    out, on, last, last_e = [], False, None, None
    for e in events:
        if e.kind == "H":
            on, last, last_e = False, None, None
            continue
        if on and last is not None and e.t - last.t >= STALL and last.t > since:
            r = ripple_at(ctx, last.t)
            if r is not None and r[3] >= last.t + STALL and not any(0 <= d - last.t <= STALL + DEATH_AFTER for d in ctx.deaths):
                out.append(fault("explorer-stall", last.t, "INFERRED: the explorer was on and nothing happened for %.0f s in ripple %s (%.0f s of it were left)"
                                 % (e.t - last.t, r[1], r[3] - last.t), [ev_line(last), ev_line(e)], inferred=True))
        if e.kind == "E" and "[explore] ON" in e.text:
            on, last = True, e
        elif e.kind == "E" and "[explore] off" in e.text:
            on, last = False, None
        elif on and is_activity(e):
            last = e
    return out


def detect_hand_moves(events, ctx, since):
    """Room changes while the explorer is on with no explorer move echo and no swarm, kite or explore row in the MOVE_WINDOW s before them.
    The explorer state is reset at each log header and when the E rows stop for ECHO_SILENCE s while D rows go on. A cluster is judged
    whole (its id is its first move) and counted when that first move is after `since`."""
    out, on, last, cause, found, last_e = [], False, None, [], [], None
    starts = sorted(r[2] for r in ctx.ripples)
    for e in events:
        if e.kind == "H":
            on, last, last_e, cause = False, None, None, []
            continue
        if e.kind in ("E", "e"):
            last_e = e.t
            if e.kind == "E" and "[explore] ON" in e.text:
                on, last = True, None
            elif e.kind == "E" and "[explore] off" in e.text:
                on, last = False, None
            if MOVER.search(e.text):
                cause.append(e.t)
            continue
        if e.sys in MOVER_SYS:
            cause.append(e.t)
        if on and last_e is not None and e.t - last_e > ECHO_SILENCE:
            on, last = False, None                  # the echo log has stopped: the state is not known
        if not e.room:
            continue
        if on and last and last.room != e.room and e.t - last.t <= MOVE_GAP:
            i = bisect.bisect_left(starts, last.t - 0.5)
            teleport = i < len(starts) and starts[i] <= e.t + 0.5          # a new ripple puts us in its first room
            j = bisect.bisect_left(cause, e.t - MOVE_WINDOW)
            explained = j < len(cause) and cause[j] <= e.t
            if not teleport and not explained and wade_at(ctx, e.t) is not None:
                found.append((last, e))
        last = e
    n, span = MOVE_CLUSTER
    k = 0
    while k < len(found):
        group = [x for x in found[k:] if x[1].t - found[k][1].t <= span]
        if len(group) < n:
            k += 1
            continue
        first = group[0][1]
        if first.t > since:
            out.append(fault("hand-move", first.t, "%d room changes with the explorer on and no explorer move echo or swarm row within %.0f s before them, in %.0f s"
                             % (len(group), MOVE_WINDOW, group[-1][1].t - first.t),
                             [dict(ev_line(b), text="room %s -> %s: %s" % (a.room, b.room, ev_line(b)["text"][:100])) for a, b in group[:4]]))
        k += len(group)
    return out


def in_tower(ctx, t, margin=0.0):
    """Inside a ripple, or in the gap to the next ripple of the wade when that gap is at most TOWER_GAP (the boon screen); a longer gap is a pause."""
    r = ripple_at(ctx, t)
    if r is None:
        return False
    later = [x[2] for x in ctx.ripples if x[0] == r[0] and x[2] > r[2]]
    nxt = min(later) if later else None
    limit = nxt if nxt is not None and nxt - r[3] <= TOWER_GAP else r[3] + 30
    return t < limit - margin


def detect_armour_swaps(events, ctx, since):
    out, lastt = [], None
    for e in events:
        if e.kind != "E" or e.t <= since or "[Armour]: Basher disabled -- swapping to" not in e.text:
            continue
        if not in_tower(ctx, e.t, margin=5.0):
            continue
        if lastt is not None and e.t - lastt < 10:
            continue                       # the double line of one swap (the incident of 2026-12-14 printed it twice)
        lastt = e.t
        out.append(fault("armour-swap", e.t, "the armour swapped to the pvp set inside the tower", [ev_line(e)]))
    return out


def detect_downtime(db_path, since, now):
    """A FINISHED wade (end_reason not open) of 5+ done ripples: the median of its ripples' (sec - combat) over the median that the same ripples
    have in the 7 days before it, same class and same band of 10 ripples. INFERRED."""
    con = sqlite3.connect(db_path)
    try:
        rows = con.execute("select r.wade, w.started, w.ended, w.class, r.ripple, r.sec - r.combat from ripples r join wades w on w.id = r.wade "
                           "where w.source = 'log' and coalesce(w.end_reason, '') != 'open' and r.done = 1 and r.sec is not null "
                           "and r.combat is not null and w.ended is not null").fetchall()
    finally:
        con.close()
    by = collections.defaultdict(list)
    for wid, started, ended, cls, ripple, down in rows:
        by[(wid, started, ended, cls)].append((ripple, max(0.0, down)))
    out = []
    for (wid, started, ended, cls), xs in sorted(by.items(), key=lambda kv: kv[0][1]):
        if ended <= since or ended > now or len(xs) < DOWNTIME_MIN_RIPPLES:
            continue
        base = [(r, d) for (w2, s2, e2, c2), ys in by.items() if w2 != wid and c2 == cls and started - WEEK <= e2 <= started for r, d in ys]
        if len(base) < DOWNTIME_MIN_BASE:
            continue
        mine, ref = [], []
        for r, d in xs:
            band = [bd for br, bd in base if (br - 1) // 10 == (r - 1) // 10]
            if len(band) >= 5:
                mine.append(d)
                ref.append(median(band))
        if len(mine) < DOWNTIME_MIN_RIPPLES:
            continue
        a, b = median(mine), median(ref)
        if b > 0 and a > DOWNTIME_FACTOR * b:
            out.append(fault("downtime", ended, "INFERRED: median downtime %.0f s per ripple (%d ripples, class %s), the median of the same ripples in the 7 days before is %.0f s (+%.0f%%)"
                             % (a, len(mine), cls, b, 100 * (a / b - 1)),
                             [{"path": db_path, "line": 0, "text": "ripples of wade %s: sec - combat, median %.1f s, p90 %.1f s; baseline %d ripples of class %s, band-matched median %.1f s"
                               % (wid, a, p90(mine), len(base), cls, b)}], inferred=True))
    return out


# --------------------------------------------------------------------------- the record
def render(f, state_mode):
    lines = ["# Fault %s" % f["id"], "", "kind: %s" % f["kind"], "time: %s" % iso(f["t"]), "summary: %s" % plain(f["summary"], 300),
             "mode: %s" % ("report-only: no fix is started" if state_mode != "on" else "on: this fault says fix wanted"),
             "status: %s" % ("INFERRED" if f.get("inferred") else "OBSERVED"), "", "## What", "", f["title"], "", "## Evidence", ""]
    lines += ["- %s:%s: %s" % (e["path"], e["line"], plain(e["text"], 300)) for e in f["evidence"]]
    lines += ["", "## False-positive risk", "", RISK.get(f["kind"], "A flag of the maintainer: no detector, no false positive."), ""]
    return "\n".join(lines)


def write_new(out, f, state_mode, content=None):
    """Write the record once. True when it is new (the file did not exist)."""
    path = os.path.join(faults_dir(out), f["id"] + ".md")
    if os.path.exists(path):
        return False
    os.makedirs(faults_dir(out), exist_ok=True)
    write_file(path, content or render(f, state_mode))
    if state_mode == "on":
        want_fix(out, f, path)
    return True


def want_fix(out, f, path):
    """`on`: the fault becomes a row of `deaths` that says fix "wanted"; wade_death.fix_next makes the fix like a death's."""
    name = "fault_" + f["id"]
    wade_death.keep(out, name, {"at": time.time(), "cause": plain(f["title"], 300), "kind": "code", "title": plain("fault: " + f["title"], 70),
                                "change": "Read the record %s. Find what makes this happen in src_new/ and make the smallest change that stops it; "
                                          "answer NO FIX when the record is wrong or the cause is not in the code." % path,
                                "rule": "", "same_as": "", "fix": "wanted", "ripple": "-", "killer": "fault " + f["kind"], "improve": [],
                                "log": path})
    os.makedirs(os.path.join(out, "deaths"), exist_ok=True)
    with open(path, encoding="utf-8") as src:
        text = src.read()
    # The console lines of a flag can hold what other players wrote; the fix (a `claude -p`) is given the record without them.
    text = text.split("### last")[0].rstrip() + "\n" if "### last" in text else text
    kept = os.path.join(out, "deaths", name + ".md")
    write_file(kept, text)
    row = wade_death.state_load(out)["deaths"][name]
    wade_death.keep(out, name, dict(row, log=kept))


# --------------------------------------------------------------------------- the flag
def parse_flag(text):
    """A flag file -> {"header": {key: value}, "note", "lines": [...]} or None when line 1 is not `LEVI FLAG v1`."""
    rows = text.splitlines()
    if not rows or rows[0].strip() != "LEVI FLAG v1":
        return None
    header, tail, seen = {}, [], False
    for row in rows[1:]:
        if seen:
            tail.append(row)
        elif row.startswith("--- last") and row.rstrip().endswith("lines ---"):
            seen = True
        else:
            k, sep, v = row.partition(": ")
            if sep:
                header[k.strip()] = v.strip()
            elif row.rstrip().endswith(":"):
                header[row.rstrip()[:-1].strip()] = ""
    return {"header": header, "note": header.get("note", ""), "lines": tail}


def flag_record(stem, path, parsed, raw):
    if parsed is None:
        title = "a flag file in an unknown format (line 1 is not `LEVI FLAG v1`)"
        body = ["first lines:"] + ["    " + plain(x, 200) for x in raw.splitlines()[:10]]
        note = ""
    else:
        note = parsed["note"]
        title = "the maintainer flagged: %s" % (note or "(no note)")
        body = ["| key | value |", "|---|---|"] + ["| %s | %s |" % (k, plain(v, 200).replace("|", "/")) for k, v in parsed["header"].items()]
        body += ["", "### last %d lines" % FLAG_TAIL, ""] + ["    " + plain(x, 300) for x in parsed["lines"][-FLAG_TAIL:]]
    fid = stem + "_flag"
    t = time.time()
    m = re.match(r"(\d{4})-(\d\d)-(\d\d)_(\d\d)(\d\d)(\d\d)$", stem)
    if m:
        try:
            t = time.mktime(tuple(int(x) for x in m.groups()) + (0, 0, -1))
        except (ValueError, OverflowError, OSError):
            pass                              # a name like 2026-99-99_000000: the time of the pickup stays
    f = {"id": fid, "kind": "flag", "t": t, "title": title, "evidence": [{"path": path, "line": 1, "text": "LEVI FLAG v1"}],
         "inferred": False, "summary": ("FLAG from the maintainer: " + note) if note else title}
    text = render(f, "flag").replace("mode: report-only: no fix is started", "mode: a flag is always a fault")
    text = text.replace("## False-positive risk", "\n".join(["## Flag", ""] + body + ["", "## False-positive risk"]))
    return f, text


def pickup_flags(profile, out, now):
    """Each flag file once. Returns the ids of the new records."""
    state, new = state_load(out), []
    seen = set(state.get("flags_seen") or [])
    for path in sorted(glob.glob(os.path.join(profile or "", "wades", "flags", "*.txt"))):
        stem = os.path.basename(path)[:-4]
        if stem in seen or now - os.path.getmtime(path) < FLAG_AGE:
            continue
        try:
            with open(path, encoding="utf-8", errors="replace") as f:
                raw = f.read()
        except OSError as e:
            log(out, "flag %s: cannot read it (%s); tried again next run" % (stem, e))
            continue
        f, text = flag_record(stem, path, parse_flag(raw), raw)
        write_new(out, f, mode(state), content=text)
        seen.add(stem)
        state_set(out, flags_seen=sorted(seen))
        new.append(f["id"])
        log(out, "flag %s: %s" % (stem, f["summary"]))
    return new


# --------------------------------------------------------------------------- the hand-off
def sanitize(text):
    """mailbox.py files a post that holds one of these words as a report that needs a person; reword them."""
    words = {"fail": "miss", "failed": "missed", "hold": "keep", "held": "kept", "doubt": "question", "doubts": "questions", "decision": "choice"}
    return re.sub(r"(?<![-\w/.=])(hold|held|doubt|doubts|fail|failed|decision)(?![-\w/=]|\.\w)",
                  lambda m: words[m.group(1).lower()], text, flags=re.IGNORECASE)


def python_exe():
    exe = "C:/Python314/python.exe"
    return exe if os.path.exists(exe) else sys.executable


def post(text):
    """The one mailbox call. Returns (ok, message)."""
    cmd = [python_exe(), "-B", MAILBOX, "post", "--from", MAILBOX_FROM, "--to", MAILBOX_TO, "--type", MAILBOX_TYPE, "--text", text]
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=POST_TIMEOUT, stdin=subprocess.DEVNULL,
                           creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    except (OSError, subprocess.SubprocessError) as e:
        return False, str(e)
    return r.returncode == 0, (r.stdout + r.stderr).strip()


def record_summary(path):
    try:
        with open(path, encoding="utf-8") as f:
            for row in f:
                if row.startswith("summary: "):
                    return row[9:].strip()
    except OSError:
        pass
    return "a fault"


def outbox(out, state):
    """(key, text) of everything that waits for a post: fault records, and death fixes that are ready."""
    items, skip = [], excluded(state)
    for path in sorted(glob.glob(os.path.join(faults_dir(out), "*.md"))):
        fid = os.path.basename(path)[:-3]
        if fid in skip:
            continue
        items.append((fid, "FAULT (mode %s%s): %s Evidence: %s" % (mode(state), ", flag" if fid.endswith("_flag") else "", record_summary(path), path.replace("\\", "/"))))
    for name, r in sorted((state.get("deaths") or {}).items()):
        if r.get("fix") == "ready" and r.get("branch") and not name.startswith("fault_"):
            items.append(("fix_" + name, "FAULT (mode %s): a fix for the death %s is ready on the branch %s (%s). Evidence: %s"
                          % (mode(state), name, r["branch"], plain(r.get("title") or "", 120), os.path.join(out, "deaths", name + ".md").replace("\\", "/"))))
    return items


def ensure_baseline(out, now):
    """Once, before anything is picked up: what exists is not new. The death fixes that wait for a release and every fault record that is already
    there are marked posted without a post, so a lost state.json never posts the history again."""
    state = state_load(out)
    if state.get("handoff_baseline"):
        return
    posted = dict(state.get("posted") or {})
    for key, _ in outbox(out, state):
        if key not in posted:
            posted[key] = {"ok": True, "tries": 0, "at": now, "last": "there before the hand-off was installed; not posted"}
    state_set(out, handoff_baseline=now, posted=posted)


def handoff(out, now, poster=None):
    """Post each new item once; a refused post is tried again at the next run, POST_TRIES times at most. Returns the keys posted."""
    poster = poster or post
    ensure_baseline(out, now)
    state = state_load(out)
    posted = dict(state.get("posted") or {})
    items = outbox(out, state)
    sent, n = [], 0
    for key, text in items:
        row = posted.get(key)
        if row and (row.get("ok") or row.get("tries", 0) >= POST_TRIES):
            continue
        if n >= POSTS_PER_RUN:
            break
        n += 1
        ok, msg = poster(sanitize(text))
        tries = (row or {}).get("tries", 0) + 1
        posted[key] = {"ok": bool(ok), "tries": tries, "at": now, "last": plain(msg, 200)}
        state_set(out, posted=posted)
        log(out, "handoff %s: %s%s" % (key, "posted" if ok else "NOT posted (try %d of %d): %s" % (tries, POST_TRIES, plain(msg, 160)),
                                      "" if ok or tries < POST_TRIES else "; given up"))
        if ok:
            sent.append(key)
    return sent


# --------------------------------------------------------------------------- the run
def decision_logs(profile, since):
    return [p for p in glob.glob(os.path.join(profile or "", "decisions", "*.log")) if os.path.getmtime(p) >= since - 86400]


def detect_all(db_path, events, ctx, since, now):
    return (detect_boon_screens(db_path, since, now) + detect_explorer_stops(events, ctx, since) + detect_explorer_stalls(events, ctx, since)
            + detect_hand_moves(events, ctx, since) + detect_armour_swaps(events, ctx, since) + detect_downtime(db_path, since, now))


def scan(profile, out, db_path, now):
    """The five detectors since the last scan; one record each, once. Returns the new fault dicts."""
    state = state_load(out)
    m = mode(state)
    if m == "off":
        return []
    since = state.get("faults_since")
    if since is None:
        since = now                       # no backfill: a client older than v4.7.665 would give a fault for each ripple
        log(out, "detectors start now (mode %s); nothing before this run is judged" % m)
    ctx = load_ctx(db_path)
    events = read_events(decision_logs(profile, since))
    found = detect_all(db_path, events, ctx, since, now)
    seen = set(state.get("faults_seen") or [])
    new, per = [], collections.Counter()
    for f in sorted(found, key=lambda f: f["t"]):
        if f["id"] in seen or os.path.exists(os.path.join(faults_dir(out), f["id"] + ".md")):
            continue
        seen.add(f["id"])               # also one that the cap drops: the 1 h look-back must not write it in a later run
        per[f["kind"]] += 1
        if per[f["kind"]] > PER_KIND_RUN:
            continue
        if write_new(out, f, m):
            new.append(f)
            log(out, "fault %s: %s" % (f["id"], f["title"]))
    for kind, n in per.items():
        if n > PER_KIND_RUN:
            log(out, "%d more faults of kind %s were found and not written (the limit is %d a run)" % (n - PER_KIND_RUN, kind, PER_KIND_RUN))
    state_set(out, faults_since=now - 3600, faults_scan_at=now, faults_seen=sorted(seen)[-3000:])
    return new


def light(profile, out, now):
    """The part of a run that needs no database: the flags and the hand-off."""
    ensure_baseline(out, now)
    new = pickup_flags(profile, out, now)
    sent = handoff(out, now)
    return new, sent


def after_import(profile, out, db_path, now):
    """From wade_report.run, after the database is built. Never stops the report."""
    try:
        ensure_baseline(out, now)
        new = scan(profile, out, db_path, now)
        weekly_if_due(out, db_path, now)
        flags, sent = light(profile, out, now)
        return new, flags, sent
    except Exception:
        import traceback
        log(out, "the fault step broke: " + plain(traceback.format_exc()[-600:], 600))
        return [], [], []


# --------------------------------------------------------------------------- the weekly check
def release_of(fault_id, changelog):
    """The newest-first CHANGELOG: the version of the first entry that names the fault id, or None."""
    m = None
    for block in re.split(r"(?m)^(?=## )", changelog):
        h = re.match(r"## (\d{4}-\d\d-\d\d) - v(\d+\.\d+\.\d+)", block)
        if h and fault_id in block:
            m = h.group(2)
    return m


def git_tag_time(tag, root=ROOT):
    try:
        r = subprocess.run(["git", "-C", root, "log", "-1", "--format=%ct", "v" + tag], capture_output=True, text=True, timeout=30, stdin=subprocess.DEVNULL,
                           creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        return float(r.stdout.strip()) if r.returncode == 0 and r.stdout.strip() else None
    except (OSError, ValueError, subprocess.SubprocessError):
        return None


def week_measures(db_path, lo, hi):
    """The wade measures of the window [lo, hi): wades, deaths per wade, deepest ripple, downtime median and p90 (None = no data)."""
    con = sqlite3.connect(db_path)
    try:
        wades = con.execute("select id, last_ripple, deaths from wades where source = 'log' and started >= ? and started < ?", (lo, hi)).fetchall()
        down = [max(0.0, r[0]) for r in con.execute(
            "select r.sec - r.combat from ripples r join wades w on w.id = r.wade where w.source = 'log' and w.started >= ? and w.started < ? "
            "and r.done = 1 and r.sec is not null and r.combat is not null", (lo, hi))]
    finally:
        con.close()
    n = len(wades)
    return {"wades": n, "deaths": sum(w[2] or 0 for w in wades) / n if n else None,
            "deepest": max((w[1] or 0 for w in wades), default=None) if n else None,
            "down_median": median(down), "down_p90": p90(down), "down_n": len(down)}


def fmt(v, digits=1, unit=""):
    return "UNKNOWN" if v is None else ("%.*f%s" % (digits, v, unit))


def fault_times(out):
    """(id, time) of each fault record, without the excluded ones (`faults exclude`)."""
    rows, skip = [], excluded(state_load(out))
    for path in glob.glob(os.path.join(faults_dir(out), "*.md")):
        fid = os.path.basename(path)[:-3]
        if fid in skip:
            continue
        m = re.match(r"(\d{4})-(\d\d)-(\d\d)_(\d\d)(\d\d)(\d\d)_", fid)
        if m:
            rows.append((fid, time.mktime(tuple(int(x) for x in m.groups()) + (0, 0, -1))))
    return rows


def news_line(out):
    """One line of the weekly page: the game's news posts that nobody has settled (tools/news_watch.py). Never raises."""
    try:
        import news_watch
        return news_watch.weekly_line(os.path.join(out, "news"))
    except Exception:
        return "News posts not settled: UNKNOWN (tools/news_watch.py could not be read)."


SMALL_SAMPLE = 5               # fewer fights than this in a cell: "(small sample)"


def pvp_section(now, csv_path=None):
    """The weekly page's section "Fights against players": per our class, fights, won, lost and unclear for this week and the week before, from
    the scorecard CSV (tools/pvp_scorecard.py: `outcome` win / loss / anything else is unclear; `started` is the fight's start). A cell with no
    fight says UNKNOWN, never 0; fewer than SMALL_SAMPLE fights adds "(small sample)". The CSV has no column for a spar or a test dummy, so
    they are counted as fights; the section says so. It prints no opponent name. Never raises: a CSV that cannot be read says UNKNOWN."""
    head = ["## Fights against players", ""]
    try:
        import pvp_scorecard
        path = csv_path or os.path.join(pvp_scorecard.DATA_DIR, pvp_scorecard.CSV_NAME)
        if not os.path.exists(path):
            return head + ["UNKNOWN: the scorecard CSV is not there (%s). No fight is counted." % path.replace("\\", "/"), ""]
        rows = list(pvp_scorecard.read_csv(path).values())
    except Exception as e:
        return head + ["UNKNOWN: the scorecard CSV could not be read (%s: %s)." % (type(e).__name__, e), ""]
    cut = [now - 2 * WEEK, now - WEEK, now]
    cells, unread = {}, 0
    for r in rows:
        try:
            t = time.mktime(time.strptime((r.get("started") or "").strip(), "%Y-%m-%d %H:%M:%S"))
        except ValueError:
            unread += 1
            continue
        for k in (0, 1):
            if cut[k] <= t < cut[k + 1]:
                cls = (r.get("our_class") or "").strip() or "(class not recorded)"
                o = (r.get("outcome") or "").strip()
                c = cells.setdefault(cls, [[0, 0, 0, 0], [0, 0, 0, 0]])[1 - k]          # index 0 = this week, 1 = the week before
                c[0] += 1
                c[1 if o == "win" else 2 if o == "loss" else 3] += 1
    out = head + ["Per our class, from the scorecard CSV (%d fights in it). A cell with no fight is UNKNOWN, never 0. Fewer than %d fights in a cell: small sample. "
                  "The CSV has no spar or test-dummy column, so every row counts as a fight; `unclear` is any outcome that is not a win or a loss." % (len(rows), SMALL_SAMPLE), ""]

    def cell(c):
        if c[0] == 0:
            return ["UNKNOWN"] * 4
        return ["%d%s" % (c[0], " (small sample)" if c[0] < SMALL_SAMPLE else ""), str(c[1]), str(c[2]), str(c[3])]

    if not cells:
        out += ["UNKNOWN: no fight in the CSV started in these two weeks."]
    else:
        out += ["| Our class | Fights this week | Won | Lost | Unclear | Fights the week before | Won | Lost | Unclear |", "|---|---|---|---|---|---|---|---|---|"]
        for cls in sorted(cells):
            out.append("| %s | %s |" % (cls, " | ".join(cell(cells[cls][0]) + cell(cells[cls][1]))))
    if unread:
        out += ["", "%d CSV rows have no readable start time and are in neither week (UNKNOWN)." % unread]
    return out + [""]


def weekly(out, db_path, now, changelog=None, tag_time=git_tag_time, pvp_csv=None):
    """Write .wades/weekly/<date>.md. Returns its path."""
    this, before = week_measures(db_path, now - WEEK, now), week_measures(db_path, now - 2 * WEEK, now - WEEK)
    rows = fault_times(out)
    mine = [(i, t) for i, t in rows if now - WEEK <= t < now]
    prev = [(i, t) for i, t in rows if now - 2 * WEEK <= t < now - WEEK]
    flags = lambda xs: sum(i.endswith("_flag") for i, _ in xs)
    if changelog is None:
        try:
            with open(os.path.join(ROOT, "CHANGELOG.md"), encoding="utf-8") as f:
                changelog = f.read()
        except OSError:
            changelog = None
    hours, unknown = [], 0
    for fid, t in rows:
        tag = release_of(fid, changelog) if changelog else None
        tt = tag_time(tag) if tag else None
        if tt is None:
            unknown += 1
        else:
            hours.append((fid, tag, (tt - t) / 3600))

    def line(name, a, b):
        return "| %s | %s | %s |" % (name, a, b)

    def change(a, b):
        return fmt(a, 2) + " | " + fmt(b, 2)

    text = ["# Weekly outcome check %s" % time.strftime("%Y-%m-%d", time.localtime(now)), "",
            "The measures of docs/goals.md. This week: %s to %s. Before: the 7 days before. UNKNOWN is no data, never 0." %
            (iso(now - WEEK)[:10], iso(now)[:10]), "",
            "| Measure | This week | The week before |", "|---|---|---|",
            line("Wades started", this["wades"], before["wades"]),
            line("Deaths per wade", fmt(this["deaths"], 2), fmt(before["deaths"], 2)),
            line("Deepest ripple", fmt(this["deepest"], 0), fmt(before["deepest"], 0)),
            line("Seconds outside combat per ripple, median (INFERRED: ripple seconds - combat seconds)", fmt(this["down_median"], 0), fmt(before["down_median"], 0)),
            line("Seconds outside combat per ripple, p90", fmt(this["down_p90"], 0), fmt(before["down_p90"], 0)),
            line("Ripples counted for the downtime", this["down_n"], before["down_n"]),
            line("Faults found (detectors + flags)", len(mine), len(prev)),
            line("Faults that came first from the maintainer (flags)", flags(mine), flags(prev)),
            line("Test flags excluded (`faults exclude`), not counted above", len(excluded(state_load(out))), "-"),
            "", "A flag is counted as first from the maintainer. Whether a detector fault was also flagged, or the other way round, is UNKNOWN: no record links them.", "",
            "## Hours from a fault to its release", ""]
    if hours:
        text += ["| Fault | Release | Hours |", "|---|---|---|"] + ["| %s | v%s | %.1f |" % h for h in hours]
    text += ["", "%d of %d fault records have no release that names them in CHANGELOG.md (UNKNOWN)." % (unknown, len(rows)) if rows else
             "No fault record exists yet: hours from fault to release is UNKNOWN."]
    text += ["", "Source: %s (wade measures), %s (faults)." % (db_path.replace("\\", "/"), faults_dir(out).replace("\\", "/")), ""]
    text += [news_line(out), ""]
    text += pvp_section(now, pvp_csv)
    path = os.path.join(out, "weekly", time.strftime("%Y-%m-%d", time.localtime(now)) + ".md")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    write_file(path, "\n".join(text))
    state_set(out, weekly_at=now)
    return path


def weekly_due(state, now):
    return now - state.get("weekly_at", 0) >= WEEK


def weekly_if_due(out, db_path, now):
    if weekly_due(state_load(out), now):
        log(out, "weekly: " + weekly(out, db_path, now))


def main(argv=None):
    """`wade_faults.py scan [--days N]`: the detectors on the real data, printed, nothing written (a dry run)."""
    import argparse
    import wade_db
    ap = argparse.ArgumentParser()
    ap.add_argument("command", choices=["scan"])
    ap.add_argument("--days", type=float, default=3)
    ap.add_argument("--profile")
    ap.add_argument("--out", default=wade_db.OUT)
    a = ap.parse_args(argv)
    profile, now = a.profile or wade_db.find_profile(), time.time()
    since = now - a.days * 86400
    db_path = os.path.join(a.out, "wades.db")
    ctx, events = load_ctx(db_path), read_events(decision_logs(profile, since))
    found = detect_all(db_path, events, ctx, since, now)
    for f in sorted(found, key=lambda f: f["t"]):
        print("%s  %s" % (f["id"], f["title"]))
    print("%d faults in the last %g days (dry run, nothing written)" % (len(found), a.days))
    return 0


if __name__ == "__main__":
    sys.exit(main())
