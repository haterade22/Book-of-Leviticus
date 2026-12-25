"""Make a DRAFT death replay scenario (src_new/tests/replay/scenarios/<id>.lua) from one analysed wade death.

    python -B tools/death_replay.py 2026-12-14_145525               # writes scenarios/2026-12-14_145525.lua
    python -B tools/death_replay.py 2026-12-14_145525 --stdout      # print it instead
    python -B tools/death_replay.py <id> --from 14:53:50 --to 14:55:26 --force
    python -B tools/death_replay.py 2026-12-24_145843 --raw --from 14:57:58   # from the raw wade record: no TODO in the timeline

The three inputs (the same files tools/wade_report.py and tools/wade_death.py use):
  - the analysis   <repo>/../.wades/deaths/<id>.md          (wade_db.OUT; WHAT HAPPENED, WHERE IT WAS LOST, THE CHANGE)
  - the raw text   <profile>/wades/deaths/<id>.txt          (wade_db.find_profile, wade_death.all_logs)
  - the decisions  <profile>/decisions/*.log                (decision_import.parse; the file whose rows cover the death)

What the draft holds, and only that (the maintainer's rule for this tool, 2026-12-14): room ids, directions and exits,
denizen ids with the names of MOBS (from our own target rows; a name must start with a/an/the), numbers and time stamps.
Never a player's name, a channel, a tell, or any line another player wrote. Raw lines that look like one are dropped on
the way in (CHANNEL), and every line of the output is checked again before it is written (refuse_private): one match and
nothing is written (exit 3).

The draft is a starting point. Its timeline is the game's side of the fight (arrivals, exits, hits, prompts, the target,
the tumble lines); what OUR code sent is in comments ("ours"), because that is what the replay must reproduce or, after a
fix, must not. Each property is a TODO that quotes the analysis line it comes from. The draft says `draft = true`, and the
replay test fails on a draft until its properties are written (src_new/tests/replay/README.md).
"""
import argparse
import datetime
import glob
import json
import math
import os
import re
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import decision_import as di  # noqa: E402
import wade_db  # noqa: E402
import wade_death  # noqa: E402
import wade_raw  # noqa: E402

ROOT = os.path.dirname(HERE)
SCEN = os.path.join(ROOT, "src_new", "tests", "replay", "scenarios")
PACKET_GAP = 0.004     # seconds between two game lines that start a new packet
WINDOW = 90.0          # seconds before the death that the draft starts, by default

STAMP = re.compile(r"^(\d\d):(\d\d):(\d\d)\.(\d\d\d) (.*)$")
PROMPT = re.compile(r"^\d\d:\d\d:\d\d:\d\d\d \[(\d+)\] \[(\d+)\]")
PROMPT_TARGET = re.compile(r"\|\((\d+)\|(\d+)%\)\|")      # our prompt: |(<target id>|<its health>%)|
EXITS = re.compile(r"^You see (?:exits leading (.+)|a single exit leading (\w+))\.$")
NO_EXITS = "There are no obvious exits."
INDOORS = re.compile(r"^[A-Z].*\. \(indoors\)$")   # a room's title: no flight from there (GMCP: details "indoors")
HEALTH_LOST = re.compile(r"^Health lost: (\d+) \(([\w ]+)\)\.")
TUMBLE = re.compile(r"^You begin to tumble agilely to the (\w+)\.$")
LEAP = re.compile(r"\bleap (\w+?)wards\b")
MOVE_ECHO = re.compile(r"^\(MNEM\): \[explore\] .*(?:moving|re-entering ->|retreating to recover ->) (\w+)\.")
WALK_ECHO = re.compile(r"^\(MNEM\): \[explore\] room clear -> moving (\w+)\.")   # the explorer's own step
GLANCE = re.compile(r"^Glancing (?:to the )?\w+")
SLAIN = re.compile(r"^You have slain ((?:a|an|the) [a-z' -]+?)(?:, retrieving the corpse)?\.$")
CANCEL = "You cease your tumbling."
ICE_SLIP = "You slip and fall on the ice"
WADE_START = re.compile(r"^You wade (\d+) ripples? deep into the tides of memory")
# Our own output (echoes, banners, the balance bars): printed in reaction to a packet, never the start of one.
OURS_LINE = re.compile(r"^(\((LEVI|MNEM|mapper|BR)\)|\(\(\(|\s*-{5,}|\||\[\[)")
MOVE_ANSWER = ("You must regain balance first.", "You must regain equilibrium first.",
               "You are recovering equilibrium and cannot move yet.")
FLIGHT_UP = "The ring of shining metal carries you up into the skies."
FLIGHT_DOWN = "You land easily, back on the ground again."
EXPLORE_OFF = re.compile(r"^\(MNEM\): \[explore\] off\b")
# The explorer prints no line when the player turns it on; a line of its own sweep says it runs ("room clear -> moving",
# "clearing this room", "slipped on the ice"). Not a "[swarm]" line: the swarm prints under the same prefix with the
# explorer off.
EXPLORE_ON = re.compile(r"^\(MNEM\): \[explore\] (?!\[swarm\]|off\b)")
TARGET_PICK = re.compile(r"^((?:a|an|the) [a-z' -]+): rank \d+ on the target list of .*\(#(\d+)\)")
DIRS = {"north", "south", "east", "west", "northeast", "northwest", "southeast", "southwest", "up", "down", "in", "out"}
SHORT = {"n": "north", "s": "south", "e": "east", "w": "west", "ne": "northeast", "nw": "northwest",
         "se": "southeast", "sw": "southwest", "u": "up", "d": "down"}
OPP = {"north": "south", "south": "north", "east": "west", "west": "east", "northeast": "southwest",
       "southwest": "northeast", "northwest": "southeast", "southeast": "northwest", "up": "down", "down": "up",
       "in": "out", "out": "in"}

# A line another player wrote or that names one: a channel ("(Party): ...", "(Web): ..."), a tell, a say, a clan line, a
# death announcement. Our own prefixes are (MNEM), (LEVI), (mapper), (BR); "[System]" is the game's queue line.
CHANNEL = [
    re.compile(r"^\((?!MNEM\)|LEVI\)|mapper\)|BR\))[^)]{1,40}\):"),
    re.compile(r"^\[(?!System\])[^\]]{1,40}\]:"),
    re.compile(r"\btells you\b|^You tell\b|\bsays?, \"|\b(?:yells|shouts|exclaims|whispers)\b", re.I),
    re.compile(r"\bhas been slain\b|\bhas bled out\b|\bslain by the might of\b"),
    re.compile(r"\bYou (?:say|emote)\b"),
]


class PrivateLine(Exception):
    pass


def private(text):
    """True when `text` looks like a line of another player (a channel, a tell, a say, an announcement)."""
    return any(p.search(text) for p in CHANNEL)


def refuse_private(lines):
    """The last check before a write: every output line, one by one. Raises PrivateLine on the first match."""
    for n, line in enumerate(lines, 1):
        if private(line):
            raise PrivateLine("line %d of the draft looks like another player's line; nothing written: %s" % (n, line[:80]))


def secs(stamp):
    h, m, s = stamp.split(":")
    return int(h) * 3600 + int(m) * 60 + float(s)


def fmt(t):
    if t < 0:
        t += 86400                     # the evening before a death shortly after midnight (build)
    h = int(t // 3600)
    m = int((t % 3600) // 60)
    return "%02d:%02d:%06.3f" % (h, m, t - h * 3600 - m * 60)


def long_dir(d):
    d = (d or "").lower()
    d = SHORT.get(d, d)
    return d if d in DIRS else None


def lua_str(s):
    return '"' + str(s).replace("\\", "\\\\").replace('"', '\\"') + '"'


def read_raw(path):
    """The raw death text -> (header, [(t, text)]): wrapped rows joined, other players' lines dropped."""
    rows, header = [], ""
    with open(path, encoding="utf-8", errors="replace") as fh:
        for raw in fh:
            line = raw.rstrip("\n")
            if line.startswith("# "):
                header = header or line[2:]
                continue
            if line.startswith("------------ ") and rows:
                t, text = rows[-1]
                rows[-1] = (t, text + " " + line[13:].strip())
                continue
            m = STAMP.match(line)
            if m:
                rows.append((int(m.group(1)) * 3600 + int(m.group(2)) * 60 + int(m.group(3)) + int(m.group(4)) / 1000,
                             m.group(5).rstrip()))
    kept = [(t, x) for t, x in rows if not private(x)]
    return header, kept, len(rows) - len(kept)


def facts(text):
    out = {}
    for part in (text or "").split():
        k, _, v = part.partition("=")
        if k and v:
            out[k] = v
    return out


def previous_day(day):
    try:
        return (datetime.date.fromisoformat(day) - datetime.timedelta(days=1)).isoformat()
    except ValueError:
        return ""


def read_decisions(paths, lo, hi, day=None):
    """D rows with lo <= t <= hi from the decision logs: [(t, rec, facts)], t in seconds of the death's `day`. A log that
    started the day before (a death shortly after midnight) has its evening rows (12:00 and later) moved a day back, so
    only its rows after midnight can fall in the window."""
    out = []
    before = previous_day(day) if day else None
    for path in paths:
        data = di.parse(path)
        head = data["header"]
        earlier = bool(before and head and head["started"].startswith(before))
        for rec in data["records"]:
            t = rec["t"] - (86400 if earlier and rec["t"] >= 43200 else 0)
            if lo <= t <= hi:
                out.append((t, rec, facts(rec.get("facts"))))
    out.sort(key=lambda r: r[0])
    return out


def find_decisions(profile, day, t):
    """The decision logs that can hold the death: those of `day` (YYYY-MM-DD) whose header starts before the time of day
    `t`, and those of the day before (a session that went on past midnight), newest start first."""
    found = []
    before = previous_day(day)
    for path in di.logs_in(os.path.join(profile or "", "decisions")):
        head = di.parse(path)["header"]
        if not head:
            continue
        started = head["started"]
        if started.startswith(day):
            if secs(started.split(" ")[1] + ".000") <= t:
                found.append((started, path))
        elif before and started.startswith(before):
            found.append((started, path))
    found.sort(reverse=True)
    return [p for _, p in found]


def analysis_sections(path):
    """The analysis -> {SECTION: [lines]} for WHERE IT WAS LOST and THE CHANGE (the property sources)."""
    out, cur = {}, None
    if not path or not os.path.exists(path):
        return out
    with open(path, encoding="utf-8", errors="replace") as fh:
        for raw in fh:
            line = raw.strip()
            head = line.strip("*# ").upper()
            if head in ("WHAT HAPPENED", "WHERE IT WAS LOST", "THE CODE", "THE CHANGE", "HOW WE IMPROVE"):
                cur = head
                out[cur] = []
                continue
            if cur and line:
                out[cur].append(line.lstrip("- ").strip())
    return out


def room_at(drows, t, before=0.05, after=6.0):
    """The room of the first D row in [t - before, t + after], or None."""
    for rt, _, f in drows:
        if t - before <= rt <= t + after and f.get("room", "").isdigit():
            return int(f["room"])
    return None


class NoDraft(Exception):
    """The inputs cannot make a draft; the message says why."""


def build(death_id, raw_path, dec_paths, analysis_path, lo=None, hi=None):
    """The draft as a list of lines (the caller checks them and writes them). Raises NoDraft."""
    header, rows, dropped = read_raw(raw_path)
    if not rows:
        raise NoDraft("no time-stamped line in " + raw_path)
    death_t = rows[-1][0]
    for t, x in rows:
        if x.startswith("You have been slain by"):
            death_t = t
    # A death shortly after midnight: the evening's lines (more than 12 h after the death's time of day) are the day
    # before, so they go before the death (negative seconds) and feed only the map before the window.
    rows = [(t - 86400 if t - death_t > 43200 else t, x) for t, x in rows]
    lo = death_t - WINDOW if lo is None else lo
    hi = death_t if hi is None else hi
    # The scenario's stamps are times of day (the harness reads HH:MM:SS): a window that would start before midnight is
    # cut there. The evening's lines still feed the map before the window (the shift above).
    cut = lo < 0
    lo = max(lo, 0.0)
    m_day = re.match(r"(\d{4}-\d\d-\d\d)_", death_id)
    drows = read_decisions(dec_paths, rows[0][0] - 30, hi + 1, m_day.group(1) if m_day else None)
    m = re.match(r"ripple (\d+), slain by (.+?), (\w+), (v[\d.]+)$", header or "")
    ripple, killer, cls, version = (int(m.group(1)), m.group(2), m.group(3), m.group(4)) if m else (None, None, None, None)

    # The rooms we stood in: an exits line that is no glance, with the room of the next D row (when no other exits line
    # comes first), and the direction of the last move line before it.
    events, ours, names = [], [], {}
    last_move, glance_until, indoors_at = None, -math.inf, -math.inf
    arrivals = []
    # The whole ripple is read for the rooms (the map the window starts with); the other events only in the window. The
    # tower reuses room numbers in every ripple, so the map starts at the last "You wade N ripples deep" line before
    # the window (the line mnemosyne/004 starts a ripple on; MAP.onRipple clears the map).
    starts = [t for t, x in rows if t <= lo and WADE_START.match(x)]
    since = starts[-1] if starts else rows[0][0]
    in_window = [(t, x) for t, x in rows if since <= t <= hi]
    exit_times = [t for t, x in in_window if EXITS.match(x) or x == NO_EXITS]
    hp_seen = []
    last_prompt_tgt = None
    # GMCP COMES BEFORE THE TEXT (the memory note bug-patterns.md: "GMCP precedes text"). The prompt line ends a
    # packet, but its Char.Vitals and IRE.Target.Info are handled when the packet arrives, before the triggers of its
    # lines. So a prompt's vitals go at the time of the packet's FIRST line: the code decided on them before it saw the
    # `Health lost:` lines of the same packet (2026-12-14_145525, 14:54:06.397: the panic row reads 54% before the
    # lines of the ash flare at .399).
    packet_start, last_line_t = None, None
    # The explorer's state when the window opens: the last on/off line before it, in the whole text (a death and the
    # rebirth start a new map, not a new explorer state).
    explore_at_start = None
    for t, x in rows:
        if t >= lo:
            break
        if EXPLORE_OFF.match(x) or EXPLORE_ON.match(x):
            explore_at_start = not EXPLORE_OFF.match(x)
    explore_now = explore_at_start
    for t, x in in_window:
        if t >= lo and not PROMPT.match(x) and not OURS_LINE.match(x):
            # A packet ends at its prompt, or at a gap: the lines of one packet share a stamp to within a few ms, and the
            # game sends some packets with no prompt ("You begin to tumble", then 10 ms later the landing).
            if packet_start is None or (last_line_t is not None and t - last_line_t > PACKET_GAP):
                packet_start = t
            last_line_t = t
        if t > glance_until and INDOORS.match(x):
            indoors_at = t
        if t < lo and (EXPLORE_OFF.match(x) or EXPLORE_ON.match(x)):
            continue
        if t < lo and not (GLANCE.match(x) or TUMBLE.match(x) or LEAP.search(x) or MOVE_ECHO.match(x)
                           or EXITS.match(x) or x == NO_EXITS):
            continue
        if GLANCE.match(x):
            glance_until = t + 0.05
            continue
        mv = TUMBLE.match(x)
        if mv:
            last_move = long_dir(mv.group(1))
            if t >= lo:
                events.append((t, "line", x))
            continue
        mv = LEAP.search(x)
        if mv and x.startswith("You "):
            last_move = long_dir(mv.group(1))
            continue
        mv = MOVE_ECHO.match(x)
        if mv:
            last_move = long_dir(mv.group(1)) or last_move
            mw = WALK_ECHO.match(x)
            if mw and t >= lo:
                events.append((t, "walk", mw.group(1)))
            continue
        mx = EXITS.match(x)
        if mx or x == NO_EXITS:
            if t <= glance_until:
                continue
            dirs = []
            if mx:
                text = mx.group(1) or mx.group(2)
                dirs = [long_dir(d.strip()) for d in re.split(r",| and ", text) if d.strip()]
                dirs = [d for d in dirs if d]
            nxt = [e for e in exit_times if e > t]
            # Up to the next room line, less the slack room_at gives that one: a D row 2 ms before the next room's
            # text is the next room's (2026-12-14_152538, 15:25:33.926).
            limit = (nxt[0] - t - 0.05) if nxt else 6.0
            room = room_at(drows, t, after=min(6.0, max(0.0, limit)))
            # Room.Info is GMCP too: the arrival goes at the start of its packet, before the packet's vitals.
            arrivals.append({"t": packet_start if (packet_start is not None and packet_start <= t) else t,
                             "room": room, "dir": last_move, "exits": dirs, "indoors": t - indoors_at <= 0.05})
            last_move = None
            continue
        mh = HEALTH_LOST.match(x)
        if mh:
            events.append((t, "hit", (int(mh.group(1)), mh.group(2))))
            continue
        mp = PROMPT.match(x)
        if mp:
            at = packet_start if packet_start is not None else t
            packet_start = None
            hp_seen.append((t, int(mp.group(1)), at))
            if t >= lo:
                events.append((t, "prompt", None))
            mt = PROMPT_TARGET.search(x)
            if mt and (mt.group(1), mt.group(2)) != last_prompt_tgt:
                last_prompt_tgt = (mt.group(1), mt.group(2))
                events.append((at, "tgthp", (mt.group(1), int(mt.group(2)))))
            continue
        ms = SLAIN.match(x)
        if ms:
            events.append((t, "slain", ms.group(1)))
            continue
        if x in MOVE_ANSWER or x == CANCEL or x.startswith(ICE_SLIP):
            events.append((t, "line", x))
            continue
        if x == FLIGHT_UP:
            events.append((t, "line", x))
            continue
        if x == FLIGHT_DOWN:
            events.append((t, "line", x))
            continue
        if EXPLORE_OFF.match(x) or EXPLORE_ON.match(x):
            on = not EXPLORE_OFF.match(x)
            if on != explore_now:
                events.append((t, "explore", on))
            explore_now = on

    # A room's exits do not change: an arrival whose exits differ from the ones its id shows most often has the id of
    # a D row that came after a further move. Its id is dropped; the walked edges below may name it again.
    seen = {}
    for a in arrivals:
        if a["room"]:
            key = tuple(sorted(a["exits"]))
            seen.setdefault(a["room"], {}).setdefault(key, 0)
            seen[a["room"]][key] += 1
    for a in arrivals:
        if a["room"]:
            best = max(seen[a["room"]].items(), key=lambda kv: kv[1])[0]
            if tuple(sorted(a["exits"])) != best:
                a["room"] = None
    # The rooms we can name by the walked edges: A -d-> B says B -opp(d)-> A. Fill an unknown room from a known one.
    edges = {}

    def learn():
        for a, b in zip(arrivals, arrivals[1:]):
            if a["room"] and b["room"] and b["dir"]:
                edges.setdefault(a["room"], {})[b["dir"]] = b["room"]
                edges.setdefault(b["room"], {})[OPP[b["dir"]]] = a["room"]
    learn()
    for _ in range(3):
        for a, b in zip(arrivals, arrivals[1:]):
            if a["room"] and not b["room"] and b["dir"] and edges.get(a["room"], {}).get(b["dir"]):
                b["room"] = edges[a["room"]][b["dir"]]
            if b["room"] and not a["room"] and b["dir"] and edges.get(b["room"], {}).get(OPP[b["dir"]]):
                a["room"] = edges[b["room"]][OPP[b["dir"]]]
        # A room line with no move line since the last arrival is a look (QL, a re-push) of the room we stand in.
        for a, b in zip(arrivals, arrivals[1:]):
            if a["room"] and not b["room"] and not b["dir"] and tuple(sorted(a["exits"])) == tuple(sorted(b["exits"])):
                b["room"], b["look"] = a["room"], True
        learn()
    for a, b in zip(arrivals, arrivals[1:]):
        if a["room"] and b["room"] == a["room"] and not b["dir"]:
            b["look"] = True
    prior = [a for a in arrivals if a["t"] < lo]
    for a in arrivals:
        if a["t"] >= lo:
            events.append((a["t"], "room", a))

    # The decision rows: the target and the denizen count (den=), and what OUR code sent (comments).
    last_den, last_tgt, last_bal, last_eq = None, None, None, None
    first_room = None
    for t, rec, f in drows:
        if first_room is None and f.get("room", "").isdigit() and t >= lo:
            first_room = int(f["room"])
        if t < lo:
            continue
        pick = TARGET_PICK.match(rec.get("pickWhy") and (rec["pick"] + ": " + rec["pickWhy"]) or "")
        tgt = f.get("tgt")
        if tgt and tgt.isdigit():
            last_tgt = tgt
        if rec["sys"] == "target" and pick:
            names[pick.group(2)] = pick.group(1)
            events.append((t, "target", (pick.group(2), pick.group(1))))
            last_tgt = pick.group(2)       # the row's facts still name the old target
        den = f.get("den")
        if den is not None and den.isdigit() and den != last_den:
            events.append((t, "den", (int(den), last_tgt)))
            last_den = den
        if (f.get("bal"), f.get("eq")) != (last_bal, last_eq):
            last_bal, last_eq = f.get("bal"), f.get("eq")
            events.append((t, "baleq", (last_bal, last_eq)))
        sent = rec.get("sent") or ""
        if re.search(r"lvmove|tumble|leap|\bfly\b|touch shield|cq all", sent):
            ours.append((t, "%s %s: %s | sent %s" % (rec["sys"], rec["pick"] or "hold", (rec["pickWhy"] or rec["hold"] or "")[:90], sent[:120])))
        elif rec["sys"] in ("swarm", "danger") and rec["pick"]:
            ours.append((t, "%s %s: %s" % (rec["sys"], rec["pick"], (rec["pickWhy"] or "")[:140])))

    # Vitals: each prompt whose health changed, with the balance and equilibrium of the latest D row.
    maxhp = None
    pct = [(t, int(f["hp"])) for t, _, f in drows if f.get("hp", "").isdigit()]
    for t, hp, _ in hp_seen:
        near = [p for pt, p in pct if abs(pt - t) <= 0.3]
        if near and near[0] >= 99:
            maxhp = max(maxhp or 0, hp)
    if maxhp is None and hp_seen and pct:
        est = []
        for t, hp, _ in hp_seen:
            near = [p for pt, p in pct if abs(pt - t) <= 0.3 and p > 0]
            if near:
                est.append(round(hp * 100.0 / near[0]))
        maxhp = sorted(est)[len(est) // 2] if est else None
    baleq = sorted([(t, v) for t, k, v in events if k == "baleq"])
    last_hp = None
    for t, hp, at in hp_seen:
        if hp == last_hp or t < lo:
            continue
        last_hp = hp
        be = [v for bt, v in baleq if bt <= t]
        events.append((at, "vit", (hp, be[-1] if be else (None, None))))
    events = [e for e in events if e[1] != "baleq"]

    sections = analysis_sections(analysis_path)
    globals_hint = {}
    # Not from our own echoes (2026-12-24): the notice of the affix Prey names "Roll Hide", and so does each boon screen that offers it.
    text_all = " ".join(x for _, x in rows if not OURS_LINE.match(x))
    if "Roll Hide" in text_all:
        globals_hint["mnemRollHide"] = "true"
    if "Convocation" in text_all:
        globals_hint["mnemConvocation"] = "true"

    # The lines -------------------------------------------------------------------------------------------------
    out = []
    w = out.append
    w("-- DRAFT death replay scenario, made by tools/death_replay.py %s. Edit it: fill each TODO, write the properties," % death_id)
    w("-- then delete `draft = true`. How: src_new/tests/replay/README.md.")
    w("-- Sources (not in git): the analysis .wades/deaths/%s.md, the raw text <profile>/wades/deaths/%s.txt," % (death_id, death_id))
    w("-- the decision log <profile>/decisions/%s." % ", ".join(os.path.basename(p) for p in dec_paths[:1]) if dec_paths else "-- no decision log found.")
    if not analysis_path:
        w("-- No analysis (.wades/deaths/%s.md): write the properties from the log." % death_id)
    if cut:
        w("-- The window was cut at 00:00:00: the stamps are times of day, and the evening before cannot be placed.")
    if dropped:
        w("-- %d line(s) of other players (channels, tells, announcements) were dropped from the raw text." % dropped)
    w("return {")
    w("  id = %s," % lua_str(death_id))
    w("  draft = true,")
    w("  death = %s, -- slain by %s, %s, %s" % (lua_str(fmt(death_t)), killer or "?", cls or "?", version or "?"))
    w("  start = %s," % lua_str(fmt(lo)))
    w("  stop = %s," % lua_str(fmt(hi)))
    # The room we stand in when the window opens: the last room walked before it.
    if prior and prior[-1]["room"]:
        first_room = prior[-1]["room"]
    w("  init = {")
    w("    class = %s, ripple = %s, maxhp = %s, room = %s," % (lua_str(cls or "Serpent"), ripple or "nil", maxhp or "nil",
                                                         first_room or "nil"))
    w("    -- TODO: the boons this death held (004 sets one global each). Seen in the text: %s"
      % (", ".join(sorted(globals_hint)) or "none"))
    w("    globals = { %s }," % ", ".join("%s = %s" % kv for kv in sorted(globals_hint.items())))
    if prior and prior[-1].get("indoors"):
        w("    indoors = true, -- the title of that room says so")
    if explore_at_start is not None:
        w("    explore = %s, -- the last \"[explore] on/off\" line before the window" % ("true" if explore_at_start else "false"))
    w("    walk = \"log\", -- the explorer's route is the log's (the `walk` events); README.md, \"The explorer's route\"")
    w("    swarm = { enabled = true, threshold = 3 },")
    w("  },")
    w("  -- The rooms of this text before the window, in order (room, the way we moved in, its exits): the map the")
    w("  -- window starts with. The harness feeds them to the real map (005 MAP.onRoom, MAP.onExitsLine); 0 = not named.")
    w("  walked = {")
    for a in prior:
        if a.get("look"):
            continue
        w("    { %s, %s, { %s } }, -- %s" % (a["room"] or 0, lua_str(a["dir"]) if a["dir"] else "nil",
                                          ", ".join(lua_str(d) for d in a["exits"]), fmt(a["t"])))
    w("  },")
    w("  -- The walked edges this text proves (room -> direction -> room):")
    for a in sorted(edges):
        w("  --   %d: %s" % (a, ", ".join("%s=%d" % (d, b) for d, b in sorted(edges[a].items()))))
    w("  timeline = {")
    # A D row's den= or target a few ms BEFORE a room's text is that room's (its GMCP came first, the text after): it goes
    # with the arrival, after it (2026-12-14_152538, 15:25:33.926 den=2, the room's text at .928).
    room_ts = sorted(a["t"] for a in arrivals if a["t"] >= lo)
    moved = []
    for t, k, v in events:
        if k in ("den", "target"):
            later = [rt for rt in room_ts if t < rt <= t + 0.05]
            if later:
                t = later[0]
        moved.append((t, k, v))
    events = moved
    # The target pick is made ON the prompt (ataxia/010 runs search_targets there, then the round); its D row is written a
    # few ms later. A pick within 10 ms after a prompt goes onto that prompt, before its round.
    prompt_ts = sorted(t for t, k, _ in events if k == "prompt")
    moved = []
    for t, k, v in events:
        if k == "target":
            before = [pt for pt in prompt_ts if t - 0.01 <= pt <= t]
            if before:
                t = before[-1]
        moved.append((t, k, v))
    events = moved
    first = {"room": 0, "vit": 1, "tgthp": 1, "prompt": 3}     # at one time, the packet's GMCP (room, then vitals) before its lines
    merged = sorted([(t, first.get(k, 2), k, v) for t, k, v in events] + [(t, 4, "ours", v) for t, v in ours],
                    key=lambda e: (e[0], e[1]))
    for t, _, kind, v in merged:
        at = "at = %s" % lua_str(fmt(t))
        if kind == "room":
            room = v["room"] if v["room"] else "nil --[[TODO: the room id]]"
            dpart = (", dir = %s" % lua_str(v["dir"])) if v["dir"] else ""
            look = " -- a look: no move line since the last room" if v.get("look") else ""
            dpart += ", indoors = true" if v.get("indoors") else ""
            w("    { %s, room = %s%s, exits = { %s } },%s" % (at, room, dpart, ", ".join(lua_str(d) for d in v["exits"]), look))
        elif kind == "hit":
            w("    { %s, hit = { %d, %s } }," % (at, v[0], lua_str(v[1])))
        elif kind == "vit":
            hp, (bal, eq) = v
            extra = "".join(", %s = %s" % (k, x) for k, x in (("bal", bal), ("eq", eq)) if x is not None)
            w("    { %s, vit = { hp = %d%s } }," % (at, hp, extra))
        elif kind == "target":
            w("    { %s, target = { id = %s, name = %s } }," % (at, v[0], lua_str(v[1])))
        elif kind == "tgthp":
            nm = (", name = %s" % lua_str(names[v[0]])) if v[0] in names else ""
            w("    { %s, target = { id = %s, hp = %d%s } }," % (at, v[0], v[1], nm))
        elif kind == "den":
            n, tgt = v
            # A target pick within 0.1 s names the denizen better than the row's facts (they still hold the old target).
            soon = [tv[0] for tt, tk, tv in events if tk == "target" and t - 0.001 <= tt <= t + 0.1]
            if soon:
                tgt = soon[0]
            ids = []
            if n >= 1 and tgt and tgt in names:
                ids.append('["%s"] = %s' % (tgt, lua_str(names[tgt])))
            for k in range(len(ids) + 1, n + 1):
                ids.append('["?%d"] = "TODO"' % k)
            todo = " -- TODO: den=%d in the D row; name the ids of THIS room" % n if n > len([i for i in ids if '"?' not in i]) else ""
            w("    { %s, den = { %s } },%s" % (at, ", ".join(ids), todo))
        elif kind == "slain":
            w("    -- %s slain: %s (remove its id from the next `den`)" % (fmt(t), v))
        elif kind == "explore":
            w("    { %s, explore = %s }," % (at, "true" if v else "false"))
        elif kind == "walk":
            w("    { %s, walk = %s }, -- the explorer: \"room clear -> moving %s\"" % (at, lua_str(v), v))
        elif kind == "prompt":
            w("    { %s, prompt = true }," % at)
        elif kind == "line":
            w("    { %s, line = %s }," % (at, lua_str(v)))
        elif kind == "trig":
            w("    { %s, trig = { %s } }," % (at, ", ".join(lua_str(a) for a in v)))
        elif kind == "ours":
            w("    -- ours %s: %s" % (fmt(t), v.replace("\n", " ")))
    w("  },")
    w("  properties = {")
    for sec in ("WHERE IT WAS LOST", "THE CHANGE"):
        for line in sections.get(sec, []):
            w("    -- TODO (%s): %s" % (sec.lower(), line))
    w("    -- { name = \"...\", at = \"HH:MM:SS.mmm\", check = function(rec, ctx) return ok, detail end },")
    w("  },")
    w("}")
    return out


# ---------------------------------------------------------------------------------------------------------------------
# --raw: the draft from the RAW WADE RECORD (misc_scripts/026, tools/wade_raw.py), since 2026-12-21. It holds what the death text
# does not: the room's list with its ids, Room.Info with the exits, every vitals packet with the mana, the afflictions. So no TODO is
# left in the timeline. The boons, the affixes, the lives and the boss come from the wade log (<profile>/wades/*.jsonl).
RAW_LINE = [re.compile(p) for p in (   # the lines that the harness has a trigger for (H.TRIGGERS), and no other line
    r"^A tentacle shoots up from the ground, wraps itself around you, and drags you back to earth\.$",
    r"^Balance used: [\d.]+s\.$", r"^You begin to tumble agilely to the \w+\.$", r"^You cease your tumbling\.$",
    r"^You tumble out of the room\.$", r"^Your inelegant departure sends your pursuers", r"^The ring of shining metal carries you up",
    r"^You land easily, back on the ground again\.", r"^You slip and fall on the ice", r"^You must regain (?:balance|equilibrium) first\.$",
    r"^You are recovering equilibrium and cannot move yet\.$", r"^\[System\]: Running queued \w+ command: LVMOVE",
    r"^\[System\]: Added LVMOVE to your ", r"^You are too stunned to be able to do anything\.$", r"^You are no longer stunned\.$",
    r"^[a-z]+(?: \d+)? was added to your balance queue\.$", r"^The elixir heals and soothes you\.$",
    r"^Your mind feels stronger and more alert\.$", r"^You feel your health and mana replenished\.$",
    r"^The roaring inferno engulfs you", r"^A twisted nightmare forms", r"^Pale vapour spills", r"^Blinding light flashes across your vision, the sacred flames",
    r"^A terrible flash and an instant of soul searing agony", r"^The pain of your burned skin meeting salve", r"^Flames lick around you",
    r"^The fires consuming you diminish", r"^The raging fire about your skin goes out")]
# Our own commands that a reader wants, by how they START: a command with words of a player in it (a tell) is none of them.
RAW_OURS = re.compile(r"^(?:setalias lv\w+ |queue \w+ |cq \w+$|tumble \w+$|leap \w+$|fly$|land$|touch shield$|activate bloodshield$|(?:[nsewud]|ne|nw|se|sw)$)")


# A queued entry or an alias of ours can hold words for a player (`setalias lvmove stand/say ...`): such a command is left out as a whole.
# What stays is masked word by word: a word that is not in RAW_WORDS (a verb of ours, a direction, a queue) and not a number comes out as "?",
# so no name can pass, whatever verb stood before it (review of ccfe08efa: "wt", "follow", "squad" and a say with an apostrophe had passed).
RAW_WORDS = frozenset("""setalias lvmove lvbash queue add addclear addclearfull prepend insert clear free freestand bal eq eqbal cq all stand tumble leap
    mountjump backflip fly land touch shield activate bloodshield clearqueue conjure lightwall glance bite garrote flay thrash backstab purge secrete camus
    combination slice smash bisect frenzy claw devour rake falcon wield left right longsword scythe whip clot restore diagnose home ride
    n e s w ne nw se sw north east south west northeast northwest southeast southwest up down in out""".split())


def mask(cmd):
    return re.sub(r"[^\W\d_]+\d*", lambda m: m.group(0) if m.group(0).lower() in RAW_WORDS else "?", cmd)


RAW_TALK = re.compile(r"\b(?:say|says|tell|reply|whisper|yell|shout|pt|gt|ct|ht|ot|clan|emote|msg|message|write)\b", re.I)


def raw_rows(path):
    """[(seconds of the day, kind, text)] of one raw record."""
    out = []
    for _, raw in wade_raw.lines_of(path):
        m = wade_raw.ROW.match(raw)
        if m:
            out.append((int(m.group(1)) * 3600 + int(m.group(2)) * 60 + int(m.group(3)) + int(m.group(4)) / 1000, m.group(5), m.group(6)))
    return out


def known_denizens():
    """The names of the measured denizens (kb/mechanics/denizen-blows.json), lower case and without the article."""
    with open(os.path.join(ROOT, "kb", "mechanics", "denizen-blows.json"), encoding="utf-8") as fh:
        return frozenset(json.load(fh)["denizens"])


def raw_record(folder, day, death_t):
    """The raw record (one part) of `day` that holds the time `death_t`, or None."""
    for path in sorted(glob.glob(os.path.join(folder, day + "_*.log*"))):
        rows = raw_rows(path)
        if rows and rows[0][0] <= death_t <= rows[-1][0]:
            return rows
    return None


def wade_facts(profile, day, t):
    """What the wade log said last before `t`: the boons held, the ripple, its affixes, the lives and the boss."""
    out = {"boons": []}
    for path in sorted(glob.glob(os.path.join(profile, "wades", day + "_*.jsonl"))):
        with open(path, encoding="utf-8", errors="replace") as fh:
            for line in fh:
                try:
                    r = json.loads(line)
                except ValueError:
                    continue
                at = time.localtime(r.get("t", 0))
                if at.tm_hour * 3600 + at.tm_min * 60 + at.tm_sec > t:
                    continue
                if r.get("e") == "held":
                    out["boons"] = [b[0] for b in r.get("b", [])]
                elif r.get("e") == "claim" and r.get("ok") is not False and isinstance(r.get("b") or r.get("name"), str):
                    out["boons"].append(r.get("b") or r.get("name"))
                elif r.get("e") == "status":
                    out.update(ripple=r.get("n"), affixes=r.get("affixes") or [], lives=r.get("lives"), boss=r.get("boss"))
    return out


def lua_list(items):
    return "{ %s }" % ", ".join(items) if items else "{}"


def lua_key(k):
    return k if re.match(r"^[A-Za-z_]\w*$", k) and k not in ("end", "in", "and", "or", "not", "for") else "[%s]" % lua_str(k)


def build_raw(death_id, rows, facts_, drows, lo, hi, cls, killer, version, own=()):
    """The scenario as a list of lines, from the raw rows."""
    boss, known = facts_.get("boss"), known_denizens()

    def mob(name):
        """The name of a denizen; "a denizen" for a word with a capital that no measured denizen has: it can be a player's name."""
        m = re.match(r"^(?:a|an|the|some) ([A-Za-z' -]+)$", name)
        return name if name == boss or m and (name == name.lower() or m.group(1).lower() in known) else "a denizen"

    def fighter(i):
        a = i.get("attrib") or ""
        return "m" in a and "x" not in a and "d" not in a
    v, affs, defs, here, room, walked, tgt = {}, set(), set(), {}, None, [], None
    events, listed, sky = [], None, set()

    def exits_of(js):
        return [long_dir(d) for d in js.get("exits") or {} if long_dir(d)]
    for n, (t, k, x) in enumerate(rows):
        if t > hi:
            break
        live = t >= lo
        if k == "V":
            new = {}
            for part in x.split():
                a, _, b = part.partition("=")
                if a in ("hp", "mp", "maxhp", "maxmp", "bal", "eq") and re.match(r"^\d+$", b):
                    new[a] = int(b)
            v.update(new)
            if live:
                events.append((t, 1, "vit = { %s }" % ", ".join("%s = %d" % (a, new[a]) for a in ("hp", "maxhp", "mp", "maxmp", "bal", "eq") if a in new)))
        elif k in ("=aff", "=def"):
            (affs if k == "=aff" else defs).clear()
            (affs if k == "=aff" else defs).update(x.split())
        elif k in ("+aff", "-aff", "+def", "-def"):
            cur = affs if k.endswith("aff") else defs
            (cur.add if k[0] == "+" else cur.discard)(x.strip())
            if live:
                events.append((t, 1, "%s = { %s = %s }" % (k[1:], lua_key(x.strip()), "true" if k[0] == "+" else "false")))
        elif k == "I":
            op, _, js = x.partition(" ")
            try:
                js = json.loads(js)
            except ValueError:
                continue
            if op == "list":
                here = {str(i["id"]): mob(i["name"]) for i in js if fighter(i)}
                if live:
                    events.append((t, 1, 'items = { op = "List", list = %s }' % lua_list(
                        ['{ %s, %s }' % (i, lua_str(nm)) for i, nm in sorted(here.items())])))
            elif op in ("add", "remove") and (fighter(js) or str(js.get("id")) in here):
                if op == "add":
                    here[str(js["id"])] = mob(js["name"])
                else:
                    here.pop(str(js["id"]), None)
                if live:
                    events.append((t, 1, 'items = { op = "%s", %s, %s }' % (op.capitalize(), js["id"], lua_str(mob(js["name"])))))
        elif k == "R":
            try:
                js = json.loads(x)
            except ValueError:
                continue
            num, d = js["num"], None
            if room and num != room["num"]:
                d = next((long_dir(a) for a, b in (room.get("exits") or {}).items() if b == num), None)
            look = room is not None and num == room["num"]
            room = js
            det = js.get("details") or []
            det = det if isinstance(det, list) else list(det) + list(det.values())
            ind, hall = "indoors" in det, js.get("environment") == "Nothing"   # the tower's own hall: no roof, and no sky (034 S._noteSky)
            if live:
                events.append((t, 1, "room = %d%s, exits = %s%s" % (num, ", dir = %s" % lua_str(d) if d else "",
                                                                   lua_list([lua_str(e) for e in exits_of(js)]),
                                                                   ", indoors = true" if ind else ', env = "Nothing"' if hall else "")))
            else:
                if not (ind or hall or "underwater" in det or str(js.get("name")).startswith("Flying above")):
                    sky.add(num)
                if not look:
                    walked.append((num, d, exits_of(js), t, ind, hall))
        elif k == "T":
            try:
                js = json.loads(x)
            except ValueError:
                continue
            if js.get("id") and str(js["id"]).isdigit():
                tgt = str(js["id"])
                hp = str(js.get("hpperc") or "").rstrip("%")
                if live and hp.isdigit():
                    nm = here.get(tgt)
                    events.append((t, 1, "target = { id = %s, hp = %s%s }" % (tgt, hp, ", name = %s" % lua_str(nm) if nm else "")))
        elif k == "P":
            if live:
                events.append((t, 1, "prompt = true"))
        elif k == "|":
            if x == "GO!" and not live:
                walked, sky = walked[-1:], set()         # a new ripple: its map starts in this room
            if not live:
                continue
            mh = HEALTH_LOST.match(x)
            if mh:
                events.append((t, 1, "hit = { %d, %s }" % (int(mh.group(1)), lua_str(mh.group(2)))))
            elif any(p.search(x) for p in RAW_LINE):
                events.append((t, 1, "line = %s" % lua_str(x.split(", retrieving")[0])))
        elif k == ">" and live and x.strip() == "curing predict recklessness":
            events.append((t, 1, 'predict = "recklessness"'))
        elif k == ">" and live and RAW_OURS.search(x) and not RAW_TALK.search(x):
            events.append((t, 5, "-- ours: %s" % mask(x[:120])))
    state = None
    # What only our own log has: the target (a pick is made ON the prompt, before its round), the explorer's steps, the live decisions.
    prompts = [t for t, _, e in events if e == "prompt = true"]
    last = None
    first_tgt = None
    for t, rec, f in drows:
        g = f.get("tgt")
        if g and g.isdigit() and g != last:
            if t < lo:
                first_tgt = g
            else:
                before = [p for p in prompts if t - 0.012 <= p <= t]
                events.append((before[-1] if before else t, 0, "target = { id = %s }" % g))
            last = g
        if lo <= t <= hi and rec["sys"] in ("swarm", "danger", "curing") and (rec["pick"] or rec["hold"]):
            events.append((t, 6, "-- live row: %s %s: %s" % (rec["sys"], rec["pick"] or "hold", ((rec["pickWhy"] or rec["hold"]) or "")[:170])))
    for t, d in facts_.get("walks", []):
        if lo - 1 <= t <= hi:
            events.append((t, 4, "walk = %s" % lua_str(d)))
    order = sorted(range(len(events)), key=lambda i: (events[i][0], 0 if events[i][1] == 0 else 1, i))
    w = []
    w.append("-- Death replay %s (ripple %s; %s, %s), from the raw wade record: tools/death_replay.py %s --raw." % (death_id, facts_.get("ripple"), cls, version, death_id))
    w.append("-- Not in git: the record, <profile>/wades/deaths/%s.txt, the decision log. How a scenario works: ../README.md." % death_id)
    w.append("return {")
    w.append("  id = %s," % lua_str(death_id))
    w.append("  draft = true,")
    w.append("  death = %s, -- slain by %s, %s, %s" % (lua_str(fmt(hi)), killer, cls, version))
    w.append("  start = %s," % lua_str(fmt(lo)))
    w.append("  stop = %s," % lua_str(fmt(hi)))
    w.append("  init = {")
    start_room = walked[-1] if walked else (0, None, [], lo, False, False)
    w.append("    class = %s, ripple = %s, maxhp = %s, maxmp = %s, room = %s," % (lua_str(cls), facts_.get("ripple"), v0(rows, lo, "maxhp"), v0(rows, lo, "maxmp"), start_room[0]))
    if start_room[4]:
        w.append("    indoors = true,")
    if start_room[5]:
        w.append('    env = "Nothing",')
    if sky:
        w.append("    sky = %s," % lua_list([str(num) for num in sorted(sky)]))
    w.append("    run = { lives = %s%s }," % (facts_.get("lives") or "nil", ", boss = %s" % lua_str(boss) if boss else ""))
    w.append("    affixes = %s," % lua_list([lua_str(a) for a in facts_.get("affixes", [])]))
    w.append("    boons = %s," % lua_list([lua_str(b) for b in facts_["boons"]]))
    w.append("    basher = { ownDenizens = %s }," % lua_list([lua_str(o) for o in own]))
    w.append("    explore = true, walk = \"log\",")
    w.append("    swarm = { enabled = true, threshold = 3 },")
    w.append("  },")
    w.append("  walked = {")
    for num, d, ex, t, *_ in short_walk(walked):
        w.append("    { %d, %s, %s }, -- %s" % (num, lua_str(d) if d else "nil", lua_list([lua_str(e) for e in ex]), fmt(t)))
    w.append("  },")
    w.append("  timeline = {")
    # The state at the start: health, mana, afflictions, defences, who is here, the target.
    s = state_at(rows, lo, mob, fighter)
    first = ["vit = { %s }" % ", ".join("%s = %d" % (a, s["v"][a]) for a in ("hp", "mp", "bal", "eq") if a in s["v"])]
    first.append('items = { op = "List", list = %s }' % lua_list(["{ %s, %s }" % (i, lua_str(nm)) for i, nm in sorted(s["here"].items())]))
    if s["aff"]:
        first.append("aff = { %s }" % ", ".join("%s = true" % lua_key(a) for a in sorted(s["aff"])))
    if s["def"]:
        first.append("def = { %s }" % ", ".join("%s = true" % lua_key(a) for a in sorted(s["def"])))
    if first_tgt:
        first.append("target = { id = %s%s }" % (first_tgt, ", hp = %s" % s["thp"] if s["thp"] and s["tgt"] == first_tgt else ""))
    w.append("    { at = %s, %s }, -- the state at the start" % (lua_str(fmt(lo)), ", ".join(first)))
    for i in order:
        t, _, e = events[i]
        w.append("    %s %s" % (e.replace("-- ", "-- " + fmt(t) + " ", 1), "") if e.startswith("--") else "    { at = %s, %s }," % (lua_str(fmt(t)), e))
    w.append("  },")
    w.append("  properties = {")
    w.append("  },")
    w.append("}")
    return [x.rstrip() for x in w]


def short_walk(walked):
    """The walk without its repeats: a step back and forth over a door that was walked both ways before teaches the map nothing."""
    out, seen = [], {}
    for w in walked:
        if out:
            edge = (out[-1][0], w[0])
            if len(out) > 1 and out[-2][0] == w[0] and seen.get(edge) and seen.get((w[0], out[-1][0]), 0) > 1:
                seen[(w[0], out[-1][0])] -= 1
                out.pop()
                continue
            seen[edge] = seen.get(edge, 0) + 1
        out.append(w)
    return out


def v0(rows, lo, key):
    out = None
    for t, k, x in rows:
        if t > lo and out is not None:
            break
        if k == "V":
            m = re.search(r"\b%s=(\d+)" % key, x)
            out = int(m.group(1)) if m else out
    return out


def state_at(rows, lo, mob, fighter):
    """Vitals, afflictions, defences, the room's list and the target just before `lo`."""
    s = {"v": {}, "aff": set(), "def": set(), "here": {}, "tgt": None, "thp": None}
    for t, k, x in rows:
        if t >= lo:
            break
        if k == "V":
            for a, b in re.findall(r"\b(hp|mp|bal|eq)=(\d+)", x):
                s["v"][a] = int(b)
        elif k in ("=aff", "=def"):
            s[k[1:]] = set(x.split())
        elif k in ("+aff", "+def"):
            s[k[1:]].add(x.strip())
        elif k in ("-aff", "-def"):
            s[k[1:]].discard(x.strip())
        elif k == "I":
            op, _, js = x.partition(" ")
            try:
                js = json.loads(js)
            except ValueError:
                continue
            if op == "list":
                s["here"] = {str(i["id"]): mob(i["name"]) for i in js if fighter(i)}
            elif op == "add" and fighter(js):
                s["here"][str(js["id"])] = mob(js["name"])
            elif op == "remove":
                s["here"].pop(str(js.get("id")), None)
        elif k == "T":
            m, h = re.search(r'"id":"(\d+)"', x), re.search(r'"hpperc":"(\d+)', x)
            if m:
                s["tgt"], s["thp"] = m.group(1), h.group(1) if h else None
    return s


def draft_raw(a, raw, decs, profile, day, lo, hi):
    """The inputs of build_raw for one death. Raises NoDraft."""
    header, rows, _ = read_raw(raw)
    died = [t for t, x in rows if x.startswith("You have been slain by")]
    if not died:
        raise NoDraft("no death line in " + raw)
    death_t = died[-1]
    m = re.match(r"ripple (\d+), slain by (.+?), (\w+), (v[\d.]+)$", header or "")
    if not m:
        raise NoDraft("no header in " + raw)
    rec = raw_record(a.records or wade_raw.client_folder(profile), day, death_t)
    if not rec:
        raise NoDraft("no raw wade record holds %s %s (they start on 2026-12-21)" % (day, fmt(death_t)))
    lo = death_t - WINDOW if lo is None else lo
    if rec[0][0] > lo:
        raise NoDraft("the part of the raw record that holds the death starts at %s, after the start of the window (%s): give --from" % (fmt(rec[0][0]), fmt(lo)))
    facts_ = wade_facts(profile, day, lo)
    facts_["ripple"] = int(m.group(1))
    facts_["walks"] = []
    for path in decs:
        head = di.parse(path)
        if not (head["header"] or {}).get("started", "").startswith(day):
            continue
        for e in head["echoes"]:
            w = WALK_ECHO.match(e["text"])
            if w:
                facts_["walks"].append((e["t"], w.group(1)))
    drows = read_decisions(decs, lo - 120, death_t + 1, day)
    return build_raw(a.death, rec, facts_, drows, lo, death_t if hi is None else hi, m.group(3), m.group(2), m.group(4), a.own)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("death", help="the death's name: <profile>/wades/deaths/<name>.txt")
    ap.add_argument("--profile", help="the Mudlet profile folder (default: the newest with a wade log)")
    ap.add_argument("--wades", default=wade_db.OUT, help="the folder with deaths/<name>.md (default: %(default)s)")
    ap.add_argument("--decisions", nargs="*", help="decision log files (default: the files of that day)")
    ap.add_argument("--from", dest="lo", help="HH:MM:SS start of the window (default: 90 s before the death)")
    ap.add_argument("--to", dest="hi", help="HH:MM:SS end of the window (default: the death)")
    ap.add_argument("--out", help="the file to write (default: src_new/tests/replay/scenarios/<name>.lua)")
    ap.add_argument("--stdout", action="store_true", help="print the draft, write nothing")
    ap.add_argument("--force", action="store_true", help="overwrite a scenario that exists")
    ap.add_argument("--raw", action="store_true", help="from the raw wade record (since 2026-12-21): denizens, exits, mana and boons are filled in")
    ap.add_argument("--records", help="the folder of the raw records (default: the client's own)")
    ap.add_argument("--own", nargs="*", default=["falcon", "phantom grizzly bear"], help="the names of our own creatures (ataxiaBasher.ownDenizens)")
    a = ap.parse_args(argv)
    profile = a.profile or wade_db.find_profile()
    raw = wade_death.all_logs(profile).get(a.death) if profile else None
    if not raw:
        print("no raw death text %s.txt in %s" % (a.death, os.path.join(profile or "?", "wades", "deaths")), file=sys.stderr)
        return 2
    m = re.match(r"(\d{4}-\d\d-\d\d)_(\d\d)(\d\d)(\d\d)", a.death)
    day = m.group(1) if m else ""
    lo = secs(a.lo + (".000" if a.lo.count(".") == 0 else "")) if a.lo else None
    hi = secs(a.hi + (".000" if a.hi.count(".") == 0 else "")) if a.hi else None
    death_t = int(m.group(2)) * 3600 + int(m.group(3)) * 60 + int(m.group(4)) if m else 0
    decs = a.decisions or find_decisions(profile, day, death_t)
    if not decs:
        print("no decision log of %s or the day before in %s (give --decisions)" % (day, os.path.join(profile, "decisions")), file=sys.stderr)
        return 2
    analysis = os.path.join(a.wades, "deaths", a.death + ".md")
    try:
        if a.raw:
            lines = draft_raw(a, raw, decs, profile, day, lo, hi)
        else:
            lines = build(a.death, raw, decs, analysis if os.path.exists(analysis) else None, lo, hi)
    except NoDraft as exc:
        print("no draft: %s" % exc, file=sys.stderr)
        return 2
    try:
        refuse_private(lines)
    except PrivateLine as exc:
        print(str(exc), file=sys.stderr)
        return 3
    text = "\n".join(lines) + "\n"
    if a.stdout:
        sys.stdout.write(text)
        return 0
    out = a.out or os.path.join(SCEN, a.death + ".lua")
    if os.path.exists(out) and not a.force:
        print("%s exists (use --force to overwrite, or --out)" % out, file=sys.stderr)
        return 1
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)
    print("wrote %s (%d lines): a DRAFT; fill its TODOs and properties" % (out, len(lines)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
