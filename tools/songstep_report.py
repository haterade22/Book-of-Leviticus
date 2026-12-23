"""The Songstep dances in one wade record: what each switch cost and bought, and what the rule would have done.

    C:/Python314/python.exe -B tools/songstep_report.py <record>              # the measurement and the replay
    C:/Python314/python.exe -B tools/songstep_report.py <record> --switches   # and every switch, the real and the replayed
    C:/Python314/python.exe -B tools/songstep_report.py <record> --projection # the rule's health projection against the record

<record> is a wade record of the fight log (misc_scripts/026_Fight_Log.lua: rows `<time> <kind> <text>`). It is read,
never written, and nothing is sent anywhere. The output names denizens, never a player.

THE MEASUREMENT (the maintainer's questions of 2026-12-15):
  sends      each `dance <name>` we sent, and what became of it: it landed (GMCP +def), or the game queued it and the next
             round's `queue addclearfull` wiped it ("[System]: All queued commands cleared."), or nothing answered
  switches   a +def of a dance other than the last one; the room then (denizens, the boss), our health and the damage we
             took in the 10 s before, how long the dance stayed, and how long the fight in that room went on
  balance    "Balance used" after a dance landed, against a flick's
  per dance  fight time (1+ denizen here), damage dealt and taken a second; the size of a swing (flick or punctuate) on
             the same denizen kind in the same ripple band in Harrying and Hawkstep; a blow of the same denizen and type
             taken in each
THE REPLAY: the real code (basher/001, 002, 020, 021 through lupa, Lua 5.1) is asked at each round the record holds
(`> queue addclearfull freestand stand`), with the room, the target, our health and the hits of the record. A switch it
picks lands 1.0 s later (the wait for balance) and costs that dance's balance. The fights keep the record's length: a
faster kill in Harrying is not simulated, so the replay counts decisions, not the time they would have saved. THE DAMAGE
IS THE RULE'S DANCE'S: a hit of the record is scaled by (the replayed dance's factor / the record's), Hawkstep 0.75, and
our health is the record's minus the extra damage of the last 20 s (the healing is taken to have met anything older).
So a replay in Harrying where the record danced Hawkstep carries a third more damage, and the lowest health it reaches
is printed.
THE PROJECTION (--projection): at each round, the fall of our health that the rule projects in the dance the record danced, against
the real fall over the next 10 s (the worst dip, and the end), by the size of the projection; at a room's entry with the
mob database's rate and without it.
"""
import bisect
import json
import os
import re
import statistics as st
import sys
from collections import defaultdict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DANCES = ("harrying", "hawkstep", "wavedance")
TIME = re.compile(r"^(\d\d):(\d\d):(\d\d\.\d+) (\S+) ?(.*)$")
WADE = re.compile(r"You wade (\d+) ripples deep")
OBJ = re.compile(r"^Objective:\s+defeat (.+?)\s*(\(\d+/\d+\))?$")
DEALT = re.compile(r"^Damage dealt: (\d+) \(([^)]*)\)")
LOST = re.compile(r"^Health lost: (\d+) \(([^)]*)\)")
BAL = re.compile(r"^Balance used: ([\d.]+)s\.")
SWING = re.compile(r"^(?:You flick out .* towards (.+)\.|Your blade's song punctuates every jab .* aimed at (.+)\.)$")
LAND_DELAY = 1.0
COST = {"harrying": 2.3, "hawkstep": 2.3, "wavedance": 1.8}


def key(name):
    return re.sub(r"^(an?|the) ", "", (name or "").lower().strip())


def med(v):
    return st.median(v) if v else float("nan")


def clock(t):
    return "%02d:%02d:%02d" % (int(t // 3600) % 24, int(t // 60) % 60, int(t) % 60)


class State:
    def __init__(self):
        self.ripple, self.boss, self.room, self.here = 0, None, None, {}
        self.dance, self.hp, self.maxhp, self.prone = None, None, None, False
        self.tid, self.tpct, self.tname, self.songstep = None, None, None, False

    def boss_here(self, name=None):
        if not self.boss:
            return False
        first = next((w for w in re.findall(r"[a-z]+", self.boss.lower()) if len(w) >= 4), "")  # as ataxiaBasher_targetIsBoss
        names = [name] if name else list(self.here.values())
        return bool(first) and any(first in (n or "").lower() for n in names)


def live(it):
    a = it.get("attrib", "")
    return "m" in a and "d" not in a and "x" not in a


def rows(path):
    day, last = 0.0, None
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            m = TIME.match(line.rstrip("\n"))
            if not m:
                continue
            t = int(m.group(1)) * 3600 + int(m.group(2)) * 60 + float(m.group(3)) + day
            if last is not None and t < last - 3600:
                day += 86400
                t += 86400
            last = t
            yield t, m.group(4), m.group(5)


def events(path):
    """(state, t, kind, text), after the state took in the row."""
    s = State()
    for t, kind, text in rows(path):
        if kind == "|":
            m = WADE.search(text)
            if m:
                s.ripple, s.boss = int(m.group(1)), None
            m = OBJ.match(text)
            if m:
                s.boss = None if re.match(r"^\d+ waves? of enemies", m.group(1)) else m.group(1)
            if text.startswith("Songstep:"):
                s.songstep = True
        elif kind == "I":
            sub, _, js = text.partition(" ")
            try:
                data = json.loads(js) if js else None
            except ValueError:
                data = None
            if sub == "list":
                s.here = {it["id"]: it.get("name", "?") for it in (data if isinstance(data, list) else []) if live(it)}
            elif sub in ("add", "update") and isinstance(data, dict):
                if live(data):
                    s.here[data["id"]] = data.get("name", "?")
                else:
                    s.here.pop(data.get("id"), None)
            elif sub == "remove" and isinstance(data, dict):
                s.here.pop(data.get("id"), None)
        elif kind == "R":
            try:
                s.room = json.loads(text).get("num", s.room)
            except ValueError:
                pass
        elif kind == "V":
            for kv in text.split():
                k, _, v = kv.partition("=")
                if k == "hp" and v.lstrip("-").isdigit():
                    s.hp = int(v)
                elif k == "maxhp" and v.isdigit():
                    s.maxhp = int(v)
        elif kind == "T":
            try:
                d = json.loads(text)
            except ValueError:
                d = {}
            if d.get("id") != s.tid:
                s.tname = None
            s.tid = d.get("id", s.tid)
            p = str(d.get("hpperc", "")).rstrip("%")
            s.tpct = int(p) if p.isdigit() else s.tpct
            s.tname = d.get("short_desc") or s.tname
        elif kind in ("+def", "-def") and text in DANCES:
            if kind == "+def":
                s.dance = text
            elif s.dance == text:
                s.dance = None
        elif kind in ("+aff", "-aff") and text == "prone":
            s.prone = kind == "+aff"
        yield s, t, kind, text


def load(path):
    out = []
    for s, t, kind, text in events(path):
        out.append(dict(t=t, kind=kind, text=text, dance=s.dance, n=len(s.here), ripple=s.ripple, hp=s.hp,
                        maxhp=s.maxhp, boss=s.boss_here(), room=s.room, names=tuple(sorted(key(n) for n in s.here.values()))))
    return out


# ---------------------------------------------------------------------------------------------------------------------
def measure(R, show):
    n = len(R)
    sends = [i for i, r in enumerate(R) if r["kind"] == ">" and r["text"].startswith("dance ")]
    kinds = defaultdict(int)
    for i in sends:
        want, t0 = R[i]["text"].split()[1], R[i]["t"]
        if R[i]["dance"] == want:
            kinds["already up when sent"] += 1
            continue
        queued, res, j = False, None, i + 1
        while j < n and R[j]["t"] - t0 < 8:
            k, x = R[j]["kind"], R[j]["text"]
            if k == "+def" and x == want:
                res = "landed" + (" after the game queued it" if queued else " at once")
                break
            if k == "+def" and x in DANCES:
                res = "another dance landed first"
                break
            if k == "|" and x == "dance %s was added to your balance queue." % want:
                queued = True
            if k == "|" and x == "[System]: All queued commands cleared." and queued:
                res = "queued by the game, then wiped by the next round's queue addclearfull"
                break
            if k == ">" and x.startswith("dance ") and x != R[i]["text"]:
                res = "another dance was sent before an answer"
                break
            j += 1
        kinds[res or "no answer in 8 s"] += 1
    print("SENDS: %d `dance` sends" % len(sends))
    for k, v in sorted(kinds.items(), key=lambda kv: -kv[1]):
        print("  %4d  %s" % (v, k))

    sw, prev = [], None
    for i, r in enumerate(R):
        if r["kind"] == "+def" and r["text"] in DANCES:
            if r["text"] != prev:
                sw.append(i)
            prev = r["text"]
    by = defaultdict(int)
    for i in sw:
        by[R[i]["text"]] += 1
    dcost, fcost = [], []
    for i, r in enumerate(R):
        flick = r["kind"] == "|" and r["text"].startswith("You flick out")
        if (r["kind"] == "+def" and r["text"] in DANCES) or flick:
            for j in range(i + 1, min(n, i + 40)):
                if R[j]["t"] - r["t"] > 0.3 or (not flick and R[j]["text"].startswith("You flick out")):
                    break
                m = BAL.match(R[j]["text"]) if R[j]["kind"] == "|" else None
                if m:
                    (fcost if flick else dcost).append(float(m.group(1)))
                    break
    print("\nSWITCHES: %d  %s" % (len(sw), dict(by)))
    print("BALANCE: a dance median %.2f s (n %d, %s); a flick median %.2f s (n %d); on switches about %.0f s"
          % (med(dcost), len(dcost), "/".join(str(x) for x in sorted(set(dcost))), med(fcost), len(fcost),
             sum(COST.get(R[i]["text"], 2.3) for i in sw)))

    fight, dealt, lost, healed = defaultdict(float), defaultdict(int), defaultdict(int), defaultdict(int)
    blows = defaultdict(lambda: defaultdict(list))
    swings = defaultdict(lambda: defaultdict(list))
    recent, open_swing, last_hp = [], None, None
    for i in range(1, n):
        a, b = R[i - 1], R[i]
        if a["n"] > 0 and a["ripple"] > 0:
            fight[a["dance"]] += max(0.0, min(b["t"] - a["t"], 5.0))
        if b["kind"] == "V" and b["hp"] is not None:
            if last_hp is not None and b["n"] > 0 and b["ripple"] > 0 and b["hp"] > last_hp:
                healed[b["dance"]] += b["hp"] - last_hp
            last_hp = b["hp"]
        if b["kind"] != "|":
            continue
        x = b["text"]
        m = SWING.match(x)
        if m:
            open_swing = (b["t"], key(m.group(1) or m.group(2)), "flick" if m.group(1) else "punctuate")
            continue
        d = DEALT.match(x)
        if d:
            if b["ripple"] > 0 and b["n"] >= 0:
                dealt[b["dance"]] += int(d.group(1))
            if open_swing and b["t"] - open_swing[0] < 0.05 and b["dance"] in DANCES:
                swings[(open_swing[1], b["ripple"] // 5, open_swing[2])][b["dance"]].append(int(d.group(1)))
            open_swing = None
            continue
        if x.startswith(("Your gear enhances", "Your paean", "Your vicious attack", "Time wreaks")):
            open_swing = None
        lo = LOST.match(x)
        if lo:
            if b["ripple"] > 0 and b["n"] > 0:
                lost[b["dance"]] += int(lo.group(1))
            who = None
            for tl in reversed(recent):
                low = tl.lower()
                who = next((k for k in set(b["names"]) if low.startswith(("a " + k, "an " + k, "the " + k, k))), None)
                if who:
                    break
            if who and b["ripple"] > 0 and b["dance"] in DANCES:
                blows[(who, lo.group(2), b["ripple"] // 5)][b["dance"]].append(int(lo.group(1)))
            continue
        if not BAL.match(x):
            recent = (recent + [x])[-8:]
    maxhp = next((r["maxhp"] for r in reversed(R) if r["maxhp"]), None) or 1
    print("\nPER DANCE (fight = 1+ denizen here, inside the tower), %% of our maximum health (%d):" % maxhp)
    print("  dance       fight s  dealt/s  taken %/s  healed %/s")
    for d in DANCES:
        f = fight[d]
        if f > 0:
            print("  %-10s %8.0f %8.0f %10.1f %11.1f" % (d, f, dealt[d] / f, 100 * lost[d] / f / maxhp, 100 * healed[d] / f / maxhp))

    def pairs(table, a, b, least, label):
        rat = []
        for k, by_d in sorted(table.items(), key=lambda kv: str(kv[0])):
            x, y = by_d.get(a, []), by_d.get(b, [])
            if len(x) >= least and len(y) >= least:
                rat.append(med(x) / med(y))
                if show:
                    print("    %-50s %7.0f (n%3d) / %7.0f (n%3d) = %.2f" % (str(k)[:50], med(x), len(x), med(y), len(y), rat[-1]))
        print("  %s: the middle of %d pairs %.2f" % (label, len(rat), med(rat)))

    print("\nTHE BOON'S NUMBERS, MEASURED:")
    band = defaultdict(lambda: defaultdict(list))
    for (k, bnd, sk), by_d in swings.items():
        for d, v in by_d.items():
            band[bnd][d].extend(v)
    for bnd in sorted(band):
        h, w = band[bnd]["harrying"], band[bnd]["hawkstep"]
        if len(h) >= 20 and len(w) >= 20:
            print("  a swing, ripples %2d-%2d: Harrying %5.0f (n %3d), Hawkstep %5.0f (n %3d): x%.2f"
                  % (bnd * 5, bnd * 5 + 4, med(h), len(h), med(w), len(w), med(h) / med(w)))
    pairs(swings, "harrying", "hawkstep", 5, "a swing on the same denizen kind, band and swing: Harrying / Hawkstep")
    pairs(blows, "hawkstep", "harrying", 3, "a blow of the same denizen, type and band: Hawkstep / Harrying")

    up, left, cnt = [], [], defaultdict(int)
    for x, i in enumerate(sw):
        end = sw[x + 1] if x + 1 < len(sw) else n - 1
        up.append(R[end]["t"] - R[i]["t"])
        j = i
        while j < n - 1 and R[j]["n"] > 0 and R[j]["room"] == R[i]["room"]:
            j += 1
        left.append(R[j]["t"] - R[i]["t"])
        cnt[(R[i]["text"], min(R[i]["n"], 4))] += 1
    print("\nA DANCE STAYED after its switch: median %.0f s, under 15 s %d of %d" % (med(up), sum(u < 15 for u in up), len(up)))
    print("THE FIGHT IN THAT ROOM went on: median %.0f s, under 5 s %d, under 10 s %d" % (med(left), sum(u < 5 for u in left), sum(u < 10 for u in left)))
    print("SWITCHES BY (dance, denizens here; 4 = 4+):", dict(sorted(cnt.items())))
    if show:
        print("\n  time      to         rip  n  hp%  taken 10s %  up s  left s  room")
        for x, i in enumerate(sw):
            r, tk, j = R[i], 0, i
            while j > 0 and r["t"] - R[j]["t"] < 10:
                m = LOST.match(R[j]["text"]) if R[j]["kind"] == "|" else None
                tk += int(m.group(1)) if m else 0
                j -= 1
            hpp = 100 * r["hp"] / r["maxhp"] if r["hp"] and r["maxhp"] else -1
            print("  %s  %-10s %3d %2d %4.0f %11.0f %6.0f %7.0f  %s%s" % (clock(r["t"]), r["text"], r["ripple"], r["n"], hpp,
                  100 * tk / (r["maxhp"] or 1), up[x], left[x], ", ".join(sorted(set(r["names"])))[:60], " BOSS" if r["boss"] else ""))


# ---------------------------------------------------------------------------------------------------------------------
def runtime():
    try:
        import lupa.lua51 as lupa
    except ImportError:
        print("\nREPLAY NOT RUN: lupa with Lua 5.1 is missing in %s" % sys.executable)
        return None
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    os.chdir(ROOT)
    lua.execute('package.path = "./src_new/tests/?.lua;" .. package.path; require("mock_mudlet")')
    lua.execute("ataxia = ataxia or {}; ataxia.settings = { separator = ';' }; ataxia.vitals = {}; ataxia.defences = {};"
                " ataxia.afflictions = {}; ataxia.bardStuff = { bashPunctuate = false }; ataxiaBasher = ataxiaBasher or {};"
                " ataxiaTemp = {}; gmcp = gmcp or {}; gmcp.Char = gmcp.Char or { Status = { class = 'Bard' } }")
    base = "src_new/scripts/levi_ataxia/levi/ataxia/basher/"
    for f in ("001_Bashing_Functions.lua", "002_Class_Bashing.lua", "020_Denizen_Blows_Data.lua", "021_Denizen_Blows.lua"):
        lua.execute('dofile("%s")' % (base + f))
    lua.execute("ataxiaBasher.inMnemosyne = true; ataxiaBasher.shielded = false; ataxiaBasher.denizenResist = {}")
    return lua


def replay(path, show):
    lua = runtime()
    if lua is None:
        return
    G = lua.globals()
    set_state = lua.eval("""function(t, n, here, ripple, boss, hp, maxhp, tid, tpct, tname, prone, room)
      getEpoch = function() return t end
      mnemSongstep = true
      ataxia.denizensHere = {}
      for id, name in pairs(here) do ataxia.denizensHere[tonumber(id)] = name end
      ataxia.mnemosyne = { _denizenCount = function() return n end, run = { ripple = ripple, boss = boss } }
      ataxia.vitals.hp, ataxia.vitals.maxhp = hp, maxhp
      ataxia.afflictions.prone = prone or nil
      target = tonumber(tid)
      secondTarget = tname
      gmcp.IRE = { Target = { Info = { id = tid, hpperc = tostring(tpct or 100) .. "%" } } }
      gmcp.Room = { Info = { num = room } }
    end""")
    hit = G.ataxiaBasher_bardDanceHit
    dance = G.ataxiaBasher_bardDance
    landed = G.ataxiaBasher_bardDanceLanded
    waiting = G.ataxiaBasher_bardDanceWaiting
    sim, pending, switches, spent, log = None, None, defaultdict(int), 0.0, []
    first = None
    rounds = 0
    agree = defaultdict(float)
    last_t, s_last = None, None
    extra, low = [], (101.0, None, 0)

    def factor(d):
        return 0.75 if d == "hawkstep" else 1.0
    for s, t, kind, text in events(path):
        if first is None and s.songstep:
            first = t
        if pending and t >= pending[1]:
            landed(pending[0])
            sim = pending[0]
            pending = None
        if s_last is not None and last_t is not None and s_last[0] > 0 and s_last[1] > 0:
            agree[(s_last[2], sim)] += max(0.0, min(t - last_t, 5.0))
        last_t, s_last = t, (len(s.here), s.ripple, s.dance)
        if first is None:
            continue
        if kind == "|":
            m = LOST.match(text)
            if m:
                a = int(m.group(1)) * factor(sim) / factor(s.dance)
                extra.append((t, a - int(m.group(1))))
                hit(a, t, factor(sim))
                if s.hp is not None and s.maxhp and s.ripple > 0:
                    while extra and t - extra[0][0] > 20:
                        extra.pop(0)
                    pct = 100.0 * (s.hp - sum(x[1] for x in extra)) / s.maxhp
                    if pct < low[0]:
                        low = (pct, t, s.ripple)
            continue
        if not (kind == ">" and text == "queue addclearfull freestand stand"):
            continue
        if not (s.tid and str(s.tid).isdigit() and s.tid in s.here and s.ripple > 0):
            continue
        rounds += 1
        while extra and t - extra[0][0] > 20:
            extra.pop(0)
        hp_now = None if s.hp is None else max(1, s.hp - sum(x[1] for x in extra))
        set_state(t, len(s.here), lua.table_from(s.here), s.ripple, s.boss, hp_now, s.maxhp, s.tid, s.tpct, s.tname, s.prone, s.room)
        w = waiting(t)
        if isinstance(w, tuple):
            w = w[0]
        if w:
            continue
        cmd = dance(";")
        if cmd:
            name = cmd.split()[1].rstrip(";")
            pending = (name, t + LAND_DELAY)
            switches[name] += 1
            spent += COST[name]
            log.append((t, sim, name, s.ripple, len(s.here), hp_now * 100 // (s.maxhp or 1) if hp_now else -1,
                        str(G.ataxiaTemp.bardDanceWhy)))
    total = sum(switches.values())
    print("\nREPLAY OF THE RULE (the real basher/002 through lupa; %d rounds in a fight):" % rounds)
    print("  switches %d %s; balance on switches %.0f s" % (total, dict(switches), spent))
    if low[1] is not None:
        print("  lowest health with the rule's dance (the record's, minus the extra damage of the last 20 s): %.0f%% at %s, ripple %d"
              % (low[0], clock(low[1]), low[2]))
    bands = defaultdict(int)
    for row in log:
        bands[row[3] // 5] += 1
    print("  switches by ripple band: %s" % ", ".join("%d-%d: %d" % (b * 5, b * 5 + 4, n) for b, n in sorted(bands.items())))
    by_dance = defaultdict(float)
    for (a, b), v in agree.items():
        by_dance[b] += v
    print("  time in a fight in each dance, the rule's: %s" % ", ".join("%s %.0f s" % (d, v) for d, v in sorted(by_dance.items(), key=lambda kv: -kv[1])))
    cal = G.ataxiaTemp.bardDanceCal
    if cal and cal.exp:
        print("  the mob database's room rate that reached us (measured / expected, over %.0f %%-s): %.2f" % (cal.exp, cal.meas / cal.exp))
    print("  time in a fight by (the record's dance, the rule's dance), s:")
    for (a, b), v in sorted(agree.items(), key=lambda kv: -kv[1]):
        if v >= 1:
            print("    %-10s -> %-10s %6.0f" % (a, b, v))
    if show:
        print("\n  the rule's switches:")
        for t, a, b, rip, nn, hpp, why in log:
            print("  %s r%-2d n%-2d hp%3d%%  %s -> %s: %s" % (clock(t), rip, nn, hpp, a, b, why))


def check(path):
    lua = runtime()
    if lua is None:
        return
    G = lua.globals()
    set_state = lua.eval("""function(t, n, here, ripple, boss, hp, maxhp, tid, tpct, tname, room, dance)
      getEpoch = function() return t end
      mnemSongstep = true
      ataxia.denizensHere = {}
      for id, name in pairs(here) do ataxia.denizensHere[tonumber(id)] = name end
      ataxia.mnemosyne = { _denizenCount = function() return n end, run = { ripple = ripple, boss = boss } }
      ataxia.vitals.hp, ataxia.vitals.maxhp = hp, maxhp
      target, secondTarget = tonumber(tid), tname
      gmcp.IRE = { Target = { Info = { id = tid, hpperc = tostring(tpct or 100) .. "%" } } }
      gmcp.Room = { Info = { num = room } }
      ataxiaTemp.bardDanceNow = dance
    end""")
    hps, samples = [], []
    for s, t, kind, text in events(path):
        if kind == "V" and s.hp and s.maxhp:
            hps.append((t, 100.0 * s.hp / s.maxhp))
        if kind == "|":
            m = LOST.match(text)
            if m:
                G.ataxiaBasher_bardDanceHit(int(m.group(1)), t, 0.75 if s.dance == "hawkstep" else 1)
            continue
        if not (kind == ">" and text == "queue addclearfull freestand stand" and s.tid and str(s.tid).isdigit()
                and s.tid in s.here and s.ripple > 0 and s.hp and s.maxhp):
            continue
        set_state(t, len(s.here), lua.table_from(s.here), s.ripple, s.boss, s.hp, s.maxhp, s.tid, s.tpct, s.tname, s.room, s.dance)
        sit = G.ataxiaBasher_bardDanceSituation(t)
        num = G.ataxiaBasher_bardDancePick(sit)[3]
        entry = (sit.roomAge or 0) < 10 and (sit.expRaw or 0) > 0
        exp_fall = max(0.0, (sit.expRate or 0) - (sit.rawRate or 0)) if entry else 0.0
        fall = num.fallK if s.dance == "hawkstep" else num.fallH
        samples.append((t, 100.0 * s.hp / s.maxhp, fall, fall + exp_fall * (0.75 if s.dance == "hawkstep" else 1)))
    ts = [h[0] for h in hps]

    def hp_at(t):
        i = bisect.bisect_right(ts, t) - 1
        return hps[i][1] if i >= 0 else None
    rows_ = []
    for t, hp, fall, with_db in samples:
        later = [hp_at(t + k) for k in (2, 4, 6, 8, 10)]
        if None not in later:
            rows_.append((fall, with_db, (hp - min(later)) / 10.0, (hp - later[-1]) / 10.0))
    print("\nTHE CHECK: %d rounds. Projected fall of health (%%/s) against the next 10 s (worst dip / end, as rates):" % len(rows_))
    for label, idx in (("the rule (measured fall)", 0), ("with the database's excess at a room's entry", 1)):
        print("  %s:" % label)
        for lo, hi in ((-99, 1), (1, 2), (2, 3), (3, 4), (4, 99)):
            v = [r for r in rows_ if lo <= r[idx] < hi]
            if v:
                print("    projected %4s..%-3s n %5d  worst dip median %5.2f  end median %5.2f  a dip of 3%%/s or more: %d"
                      % (lo if lo > -99 else "", hi if hi < 99 else "", len(v), med([r[2] for r in v]), med([r[3] for r in v]),
                         sum(1 for r in v if r[2] >= 3)))


def main(argv):
    if len(argv) < 2 or argv[1].startswith("-"):
        print(__doc__)
        return 2
    path, show = argv[1], "--switches" in argv
    if "--projection" in argv:
        check(os.path.abspath(path))
        return 0
    measure(load(path), show)
    replay(os.path.abspath(path), show)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
