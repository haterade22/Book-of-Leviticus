#!/usr/bin/env python3
"""Replay our filed fights through the shipped DEFEND / LEAVE advisor (misc_scripts/054_Fight_State.lua) and the
leave key's choice (055_Leave.lua), in the real Lua under lupa.

    python -B tools/fight_state_replay.py [<log> ...]     # default: every log in kb/raw/logs/ours and the Sentinel loss
    python -B tools/fight_state_replay.py --all           # also print the logs in which the advisor said nothing
    python -B tools/fight_state_replay.py --wings         # as if we had wings (the Serpent fights of 2026-12-17 had none to use)

Per log: each change of the state with its time, the reason, the move that `pvpleave` had sent at that moment ("held" =
we could not move: the game's queue holds it), and the seconds to our death when we died within DEATH_FAR s.

What is real: the class triggers (determine_class/*) and their patterns, the limb lines, the GMCP affliction and defence
rows, the curing handlers, the kill alarms, the group danger count, the advisor. What is NOT in a log, and so is MODEL here:
  * our health is a WORD in the prompt. It is worked out from the `Health lost: N` rows on a pool of MAX_HP, inside the band of the word
    (HELP 4.11.1: Full 100, Healthy over 75, Wounded over 50, Maimed over 25, Dying over 0);
  * our mana is not read (the ABSOLVE and CATHARSIS signals stay silent);
  * before the first room line of a log the way out is "N" (a live room has its exits from GMCP);
  * a room has no number: its name and its exits stand in for it, and the opponent is "here" from his last line on.
All numbers are OURS (our logs) through that model, UNCHECKED.

Exit status: 0, or 2 = NOT RUN (no lupa).
"""
import glob
import os
import re
import sys

try:
    import lupa.lua51 as lupa
except ImportError:
    lupa = None

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
LEVI = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi")
TRIG = os.path.join(ROOT, "src_new", "triggers", "levi_ataxia", "for_levi", "leviticus")
SENTINEL = os.path.join(ROOT, "kb", "raw", "logs", "2026-08-19_leviticus_blademaster-vs-sentinel_loss_Sentinel.txt")
MAX_HP = 9000.0
DEATH_FAR = 120.0
BAND = {"Full": (99.9, 100.0), "Healthy": (75.1, 99.9), "Wounded": (50.1, 75.0), "Maimed": (25.1, 50.0), "Dying": (0.1, 25.0), "Dead": (0.0, 0.0)}
TAGS = {"AST": "asthma", "SLI": "slickness", "ANO": "anorexia", "IMP": "impatience", "PAR": "paralysis", "WEA": "weariness",
        "prone": "prone", "sen": "sensitivity", "clu": "clumsiness", "Rl2": "damagedrightleg", "La2": "damagedleftarm",
        "rl1": "brokenrightleg", "la1": "brokenleftarm", "hae": "haemophilia"}
STATES = ("LEAVE", "DEFEND", "EASED", "RECOVER", "FOLLOWED", "READY")
DIRS = {"north": "n", "east": "e", "south": "s", "west": "w", "northeast": "ne", "southeast": "se", "southwest": "sw",
        "northwest": "nw", "up": "u", "down": "d", "in": "in", "out": "out"}

SETUP = r"""
package.path = "src_new/tests/?.lua;" .. package.path
local mock = require("mock_mudlet")
__clock = 0
getEpoch = function() return __clock end
local handlers = {}
registerAnonymousEventHandler = function(ev, fn)
  handlers[ev] = handlers[ev] or {}
  table.insert(handlers[ev], fn)
  return #handlers[ev]
end
killAnonymousEventHandler = function() end
raiseEvent = function(ev, ...)
  for _, fn in ipairs(handlers[ev] or {}) do
    if type(fn) == "string" then fn = _G[fn] end
    if fn then fn(ev, ...) end
  end
end
send = function() end
tempTimer = function() return 1 end
killTimer = function() end
table.save, table.load = function() end, function() end
io.exists = function() return false end
table.contains = table.contains or function(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
selectCurrentLine, fg, bg = function() end, function() end, function() end
dwWatch = { onLine = function() end }
cecho, echo, decho, deselect, resetFormat = function() end, function() end, function() end, function() end, function() end
ataxiaEcho, leviDebug, ataxia_setWarning = function() end, function() end, function() end
ataxia_boxEcho = function(text) if text:find("^LEAVE: ") then __box = true end end
playSoundFile = function() end
ataxia = { settings = { separator = ";" }, playersHere = {}, afflictions = {}, defences = {}, channels = {}, bals = { used = {} },
  vitals = { bal = true, eq = true, bleed = 0 }, curingprio = {}, prioritySwaps = {}, parrying = {}, mnemosyne = {} }
ataxiaTemp = { class = __class }
ataxiaTables, ataxiaBasher, pariah, partyrelay = {}, { enabled = false }, {}, true
ataxiaNDB = { players = {} }
affed = function(a) return ataxia.afflictions[a] end
gmcp = { Char = { Status = { class = __class }, Name = { name = __wings and "Leviticus" or "Nobody" }, Vitals = { hp = "100", maxhp = "100" },
  Afflictions = { Add = {}, Remove = {} } }, Room = { Info = { num = "start", name = "start", exits = { n = "?" } } } }
getdirectionn, random_direction = function() end, "n"
retardationOn, retardationOff, checkDamnationThreat, ataxia_tryVultureTalon = function() end, function() end, function() end, function() end
ataxia_isClass = function(c) return type(__class) == "string" and __class:lower() == c:lower() end
__tar = {}
haveAff = function(a) return __tar[a] end
isAffCertainV3 = haveAff -- MODEL: the log has our belief, not how sure it was
ataxiaBasher_onDeath = function() end
function __gain(a) gmcp.Char.Afflictions.Add = { name = a }; gotAff() end
function __lose(a) gmcp.Char.Afflictions.Remove = { a }; lostAff() end
function __vitals(hp, bal, eq)
  gmcp.Char.Vitals.hp, gmcp.Char.Vitals.maxhp = tostring(hp * 100), "10000"
  ataxia.vitals.bal, ataxia.vitals.eq = bal, eq
  raiseEvent("gmcp.Char.Vitals")
end
function __room(name, exits, inside)
  local e = {}
  for d in exits:gmatch("%S+") do e[d] = d end
  gmcp.Room.Info = { num = name .. "|" .. exits, name = name, exits = e, details = inside and { "indoors" } or {} }
  if classDetect then classDetect.onRoomChanged() end
  raiseEvent("gmcp.Room.Info")
end
function __capture()
  __shown = {}
  ataxia_decision = function(sys, act, why, opts)
    if sys == "fightstate" and act ~= "JUSTICE" then -- JUSTICE is a record of a blow, no state
      local move = ataxiaLeave.best()
      __shown[#__shown + 1] = { t = __clock, state = act, why = why,
        move = move and move.text or "none", wait = move and move.wait or false, box = __box or false }
      __box = false
    end
  end
end
"""

FILES = [
    "ataxia/ataxia/007_Pariah_things.lua", "levi_scripts/class_detect/001_Class_Detect_Engine.lua",
    "ataxia/004_Aff_gains_losses.lua", "levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua",
    "levi_scripts/algedonic_defense_1.0/003_Kill_Alarms.lua", "ataxia/can(x)/003_Lock_breakers.lua",
    "ataxia/self_limb_tracking/002_Track_The_Damage.lua", "ataxia/ataxia/013_Opponent_Data.lua",
    "ataxia/ataxia/014_Opponent_Model.lua", "ataxia/misc_scripts/036_Group_Danger.lua", "ataxia/misc_scripts/038_Own_Items.lua",
    "ataxia/mnemosyne/009_Swarm_Tactics.lua", "ataxia/misc_scripts/054_Fight_State.lua", "ataxia/misc_scripts/055_Leave.lua",
]
TRIGGERS = ["determine_class/*.lua", "407_Player_Slain.lua", "curing_bals/006_Active_Used.lua", "curing_bals/007_Active_Ready.lua",
            "658_Behead_start.lua", "659_Behead_two.lua", "821_Justice_On_Us.lua"]


def herb_table():
    """The inline script that makes the Algedonic namespace (the herb table), from src_new/scripts/_groups.yaml."""
    import yaml
    with open(os.path.join(ROOT, "src_new", "scripts", "_groups.yaml"), encoding="utf-8") as f:
        stack = [yaml.load(f, Loader=getattr(yaml, "CSafeLoader", yaml.SafeLoader))]
    while stack:
        x = stack.pop()
        if isinstance(x, dict):
            if "Algedonic.whatcures =" in (x.get("script") or ""):
                return x["script"]
            stack.extend(x.values())
        elif isinstance(x, list):
            stack.extend(x)
    raise SystemExit("no Algedonic.whatcures script in _groups.yaml")


HERBS = []


def trigger_files():
    """-> [(compiled pattern, the Lua body)] of the real triggers, from their YAML headers."""
    import yaml
    out = []
    for pat in TRIGGERS:
        for path in sorted(glob.glob(os.path.join(TRIG, *pat.split("/")))):
            with open(path, encoding="utf-8") as f:
                text = f.read()
            head, body = text.split("]]--", 1)
            meta = yaml.safe_load(head.replace("--[[mudlet", "", 1))
            for p in meta.get("patterns") or []:
                src = p["pattern"] if p["type"] == 1 else re.escape(p["pattern"]) + ("$" if p["type"] == 3 else "")
                if p["type"] in (2, 3):
                    src = "^" + src
                out.append((re.compile(src), os.path.basename(path), body))
    return out


def seconds(clock):
    h, m, s = clock.split(":")[:3]
    return int(h) * 3600 + int(m) * 60 + float(s)


class Replay:
    def __init__(self, our_class, opponent, opponent_class=None, wings=False, triggers=None):
        self.lua = lupa.LuaRuntime(unpack_returned_tuples=True)
        g = self.g = self.lua.globals()
        g["__class"], g["__wings"] = our_class, wings
        self.lua.execute(SETUP)
        self.errors = {}
        if not HERBS:
            HERBS.append(herb_table())
        self.lua.execute(HERBS[0])
        for f in FILES:
            with open(os.path.join(LEVI, *f.split("/")), encoding="utf-8") as h:
                src = h.read()
            try:
                self.g["__src"], self.g["__srcname"] = src, "@" + f
                self.lua.execute("assert(loadstring(__src, __srcname))()")
            except lupa.LuaError as e:
                self.errors[f] = str(e).split("\n")[0][:200]
        self.lua.execute("classDetect.config.apiLookupEnabled = false classDetect.config.echoSwitches = false "
                         "ataxia_switchCuringsetSend, ataxia_sendCuringPriority = function() end, function() end __capture()")
        g.target = opponent
        if opponent_class:
            self.lua.execute('ataxiaNDB_getClass = function(n) if type(n) == "string" and n:lower() == "%s" then return "%s" end end'
                             % (opponent.lower(), opponent_class))
        self.opponent = opponent
        self.triggers = triggers if triggers is not None else trigger_files()
        self.bodies, self.seen = {}, {}
        self.hp, self.here, self.room, self.died, self.kills = 100.0, None, None, [], []
        self.bal = self.eq = True
        self.name = self.last = None
        self.fought = 0.0

    def guard(self, what, fn, *args):
        try:
            return fn(*args)
        except lupa.LuaError as e:
            self.errors.setdefault(what, str(e).split("\n")[0][:200])

    def line(self, t, text):
        g = self.g
        g["__clock"] = t
        g.line = text
        m = re.match(r"Health lost: (\d+)", text)
        if m:
            self.hp = max(0.1, self.hp - int(m.group(1)) * 100.0 / MAX_HP)
            self.guard("hurt", g.ataxiaFightState.onHurt, m.group(1))  # trigger 351 (its other readers belong to the basher)
        if text.startswith("You have been slain by") or text.startswith("You have been slain."):
            self.died.append(t)
        m = re.match(r"You have slain (\w+)", text)
        if m:
            self.kills.append((t, m.group(1)))
        if "dealt " in text and "damage to your" in text:
            self.guard("limb", g.ataxia_parseLimbDamageLine, text)
        if text not in self.seen:
            self.seen[text] = [(p.match(text) or p.search(text), n, b) for p, n, b in self.triggers if p.search(text)]
        for mt, name, body in self.seen[text]:
            if body not in self.bodies:
                self.bodies[body] = self.lua.eval("function(src, name) return assert(loadstring(src, name)) end")(body, name)
            g.matches = self.lua.table_from([mt.group(0)] + [x or "" for x in mt.groups()])
            self.guard(name, self.bodies[body])
        if g.ataxiaOpponent:
            self.guard("opponent", g.ataxiaOpponent.onLine, text)
        opp = self.opponent
        if opp and text.startswith(opp):
            gone = re.match(re.escape(opp) + r"\b.{0,40}\b(leaves|tumbles out|departs|has been slain)", text)
            g.ataxia.playersHere = self.lua.table_from([] if gone else [opp])
        # A room: its name row comes before "You see exits leading ..." / "You see a single exit leading ...".
        m = re.match(r"You see (?:exits|a single exit) leading (.+)\.$", text)
        if m and self.name:
            exits = " ".join(DIRS[w] for w in re.findall(r"[a-z]+", m.group(1)) if w in DIRS)
            if self.name != self.room:
                self.room = self.name
                g.ataxia.playersHere = self.lua.table_from([])  # GMCP sends the new room's list; his next line puts him here
                self.guard("room", g["__room"], self.name, exits, "(indoors)" in self.name)
        if re.match(r"[A-Z][^|]{3,90}\.(?: \((?:indoors|road)\))*$", text) and not text.startswith(("You ", "A ", "An ", "The ")) or re.search(r"\((?:indoors|road)\)$", text):
            self.name = text

    def prompt(self, t, word=None, hp=None, bal=True, eq=True):
        self.g["__clock"] = t
        if word in BAND:
            lo, hi = BAND[word]
            self.hp = min(hi, max(lo, self.hp if word != "Full" else 100.0))
        if hp is not None:
            self.hp = hp
        self.guard("prompt", self.g.ataxiaFightState.onPrompt)  # trigger 318
        self.guard("vitals", self.g["__vitals"], self.hp, bal, eq)
        # The time in which the advisor sees a fight at all (a player's hit in the last WINDOW s).
        if self.last is not None and self.g.ataxiaFightState and self.g.ataxiaFightState.gate() is None:
            self.fought += min(5.0, t - self.last)
        self.last = t

    def aff(self, t, kind, name):
        self.g["__clock"] = t
        self.guard("aff " + kind + name, self.g["__gain" if kind == "+" else "__lose"], name)

    def shown(self):
        out = []
        for r in self.g["__shown"].values():
            out.append({k: r[k] for k in ("t", "state", "why", "move", "wait", "box")})
        return out


def replay_fightlog(path, wings=False, triggers=None):
    with open(path, encoding="utf-8", errors="replace") as f:
        rows = f.read().split("\n")
    head = rows[0]
    opp = re.search(r"opponent (\w+)", head).group(1)
    ours = re.search(r"our class ([\w ]+?) \|", head).group(1)
    theirs = re.search(r"attacked by (\w+)", head)
    theirs = theirs.group(1) if theirs else None
    for r in rows[-12:]:
        m = re.search(r"oppclass (\w+)", r)
        if m:
            theirs = m.group(1)
    R = Replay(ours, opp, theirs, wings, triggers)
    t0 = t = None
    first = next((m.group(1) for m in (re.match(r"[\d:.]+ P H: (\w+)", r) for r in rows) if m), None)
    if first in BAND:  # the log can start inside a fight: no fall from 100% that never was
        R.hp = BAND[first][1]
        R.g.gmcp.Char.Vitals.hp = str(int(R.hp))
    for r in rows:
        p = r.split(" ", 2)
        if len(p) < 3 or not re.match(r"\d\d:\d\d:\d\d", p[0]):
            continue
        t = seconds(p[0])
        t0 = t if t0 is None else t0
        kind, text = p[1], p[2]
        if kind == "|":
            R.line(t, text)
        elif kind == "P":
            m = re.match(r"H: (\w+), M: [\w ]+, E: \w+, W: \w+ ?(\S*)", text)
            if m:
                R.prompt(t, word=m.group(1), bal="x" in m.group(2).split("-")[0], eq="e" in m.group(2).split("-")[0])
        elif kind in ("+aff", "-aff"):
            R.aff(t, kind[0], text.strip())
        elif kind == "+def":
            R.g.ataxia.defences[text.split(" (")[0]] = True
        elif kind == "-def":
            R.g.ataxia.defences[text.split(" (")[0]] = None
        elif kind in ("+tar", "-tar"):
            for a in text.split():
                R.g["__tar"][a] = True if kind == "+tar" else None
    return R, t0, t, opp, ours, theirs


def replay_sentinel(path, wings=False, triggers=None):
    """Our oldest loss: a screen log with our own prompt (health, mana and the affliction tags), no GMCP rows."""
    R = Replay("Blademaster", "Grulk", "Sentinel", wings, triggers)
    held, t, t0, queue = set(), None, None, []
    with open(path, encoding="utf-8", errors="replace") as f:
        rows = f.read().split("\n")
    for r in rows:
        m = re.match(r"(\d\d:\d\d:\d\d):(\d{3}) \[(\d+)\] \[\d+\] \|\(Grulk\)\|\[ (?:\[ (.*?)\]\])?", r)
        if not m:
            queue.append(r)
            continue
        t = seconds(m.group(1)) + int(m.group(2)) / 1000.0
        t0 = t if t0 is None else t0
        want = {TAGS[re.sub(r"\(.*", "", w)] for w in (m.group(4) or "").split("(Locks")[0].split() if re.sub(r"\(.*", "", w) in TAGS}
        for q in queue:
            R.line(t, q)
            if q.startswith("You have been slain") or "You have been slain" in q:
                R.died.append(t)
        queue = []
        for a in sorted(want - held):
            R.aff(t, "+", a)
        for a in sorted(held - want):
            R.aff(t, "-", a)
        held = want
        R.prompt(t, hp=min(100.0, int(m.group(3)) * 100.0 / 14906.0))
    for q in queue:
        if "slain" in q and "You" in q:
            R.died.append(t)
    return R, t0, t, "Grulk", "Blademaster", "Sentinel"


def table(path, wings=False, triggers=None):
    fn = replay_sentinel if path.endswith(".txt") else replay_fightlog
    R, t0, t1, opp, ours, theirs = fn(path, wings, triggers)
    rows = []
    for s in R.shown():
        death = min((d - s["t"] for d in R.died if d >= s["t"]), default=None)
        rows.append({"t": s["t"] - t0, "state": s["state"], "why": s["why"], "move": s["move"], "held": s["wait"] or None, "box": bool(s["box"]),
                     "death": death if death is not None and death <= DEATH_FAR else None})
    return {"log": os.path.basename(path), "opponent": opp, "our_class": ours, "his_class": theirs, "length": (t1 or 0) - (t0 or 0), "fought": R.fought,
            "died": [d - t0 for d in R.died], "kills": [(k - t0, n) for k, n in R.kills], "rows": rows, "errors": R.errors}


def main(argv):
    if lupa is None:
        print("NOT RUN: fight_state_replay needs lupa with Lua 5.1 (C:/Python314/python has it)")
        return 2
    os.chdir(ROOT)
    paths = [a for a in argv if not a.startswith("--")] or sorted(glob.glob("kb/raw/logs/ours/*.log")) + [SENTINEL]
    trig = trigger_files()
    quiet, count, boxes = [], dict.fromkeys(STATES, 0), 0
    by_outcome = {"won": [0, 0], "lost": [0, 0], "unfinished": [0, 0]}  # outcome -> [logs, boxes]
    for p in paths:
        d = table(p, "--wings" in argv, trig)
        for what, err in d["errors"].items():
            print("  FAULT %s: %s" % (what, err))
        outcome = "lost" if d["died"] else "won" if d["kills"] else "unfinished"  # we died / we killed / neither
        by_outcome[outcome][0] += 1
        for r in d["rows"]:
            count[r["state"]] += 1
            boxes += r["box"]
            by_outcome[outcome][1] += r["box"]
        if not d["rows"] and not d["died"] and "--all" not in argv:
            quiet.append("%s (%.0f s, a fight in %.0f s of it, %d kills)" % (d["log"], d["length"], d["fought"], len(d["kills"])))
            continue
        print("%s: %s vs %s (%s), %.0f s (a fight in %.0f s of it), died %s, our kills %d, lines: %s" % (
            d["log"], d["our_class"], d["opponent"], d["his_class"] or "class ?", d["length"], d["fought"],
            ", ".join("%.1f" % x for x in d["died"]) or "no", len(d["kills"]),
            ", ".join("%s %d" % (s, sum(r["state"] == s for r in d["rows"])) for s in STATES)))
        for r in d["rows"]:
            print("  %7.1f %-8s %s%s%s%s" % (r["t"], r["state"], "[box] " if r["box"] else "", r["why"], " | held: " + r["held"] if r["held"] else "",
                                        " | death in %.1f s" % r["death"] if r["death"] is not None else ""))
    print("said nothing (%d logs): %s" % (len(quiet), "; ".join(quiet)))
    print("OURS through the replay's model, UNCHECKED: %d boxes; %s lines in %d logs (a box is one of the LEAVE)" % (
        boxes, ", ".join("%d %s" % (count[s], s) for s in STATES), len(paths)))
    print("OURS through the replay's model, UNCHECKED, boxes by the outcome of the log: %s" % "; ".join(
        "%s %d boxes in %d logs" % (k, v[1], v[0]) for k, v in by_outcome.items()))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
