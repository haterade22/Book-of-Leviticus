"""How right is V3's belief about the target? Replay our fight logs through the REAL tracker, before and after a change.

Each log in kb/raw/logs/ours is replayed through the real Lua of the tracker (017, curing/002, affliction_tracking_core/007
and 008) twice: once as it stood at the BEFORE revision (default: 76e8f7f6, the last with the 4/2/1 eat weights) and
once as it stands in the working tree. Lupa runs Lua 5.1, as Mudlet does.

What drives it (all from the log, nothing from the old tracker's own deductions):
  +tar rows        our landings ("tar afflicted"): applyAffV3 for each affliction in the row
  his eat line     targetAteWrapper(herb), mineral or herb (the eat triggers do the same)
  his smoke line   onSmokeCureV3
  his apply line   onSalveCureV3(body|skin|head), else the slickness proof alone
  his tree line    onTargetTreeV3
  his focus line   onTargetFocusV3
  his FITNESS line weariness proved absent, then asthma and weariness erased (passive_active/007)
-tar rows are NOT used: they are the old tracker's own conclusions.

The evidence it scores: a line that proves an affliction ABSENT (SOURCE: each blocks the action, kb/afflictions/
cure-channels.md): a smoke (asthma), an apply (slickness), a tree (paralysis), a focus (impatience), an eat (anorexia),
FITNESS (weariness). Just before the line is charged, V3's probability p of that affliction is read. A row is a MISS
when p >= 0.3 (haveAff would have said yes). Brier = mean of p^2 (lower is better). "contested" = rows where the two
versions differ by more than 1e-6. Evidence is one-sided (absence only; no log line proves presence for every class),
so read the contested rows, not the totals alone.

Usage: python -B tools/v3_replay_accuracy.py [--before REV] [--rows] [log ...]   (default: every kb/raw/logs/ours/*.log)
"""
import glob
import os
import re
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opponent_model as om  # noqa: E402

try:
    import lupa.lua51 as lupa
except ImportError:
    lupa = None

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FILES = [
    "src_new/scripts/levi_ataxia/levi/ataxia/017_Affliction_Management.lua",
    "src_new/scripts/levi_ataxia/levi/ataxia/curing/002_Wide_Groups.lua",
    "src_new/scripts/levi_ataxia/levi/ataxia/affliction_tracking_core/007_Branching_State_Tracker.lua",
    "src_new/scripts/levi_ataxia/levi/ataxia/affliction_tracking_core/008_V3_Integration.lua",
]
BEFORE = "76e8f7f6"
# The herb row of V3's table for each thing eaten (the eat triggers, src_new/triggers/.../herbs/).
HERB = {"aurum": "kelp", "kelp": "kelp", "plumbum": "goldenseal", "goldenseal": "goldenseal",
        "argentum": "lobelia", "lobelia": "lobelia", "ferrum": "ginseng", "ginseng": "ginseng",
        "magnesium": "bloodroot", "bloodroot": "bloodroot", "stannum": "ash", "ash": "ash",
        "cuprum": "bellwort", "bellwort": "bellwort"}
FITNESS = r"^{T} draws a deep, measured breath\.$"     # class-cures.md, Fitness (test_opponent_model.py)
PROOF = {"smoke": "asthma", "apply": "slickness", "tree": "paralysis", "focus": "impatience", "eat": "anorexia",
         "fitness": "weariness"}
SETUP = r"""
package.path = ROOT .. "/src_new/tests/?.lua;" .. package.path
mock = require("mock_mudlet")
table.contains = table.contains or function(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
NOW = 0
getEpoch = function() return NOW end
raiseEvent = function() end
checkTargetLocks = function() end
ataxiaEcho, ataxia_Echo, zgui, cecho, fg, echo = function() end, function() end, nil, function() end, function() end, function() end
ataxiaTemp, tAffs, affTimers = { tarAffTimers = {} }, {}, {}
tBals = { tree = true, focus = true, plant = true, timers = {} }
ataxiaNDB_getClass = function() return nil end
haveDef = function() return false end
gmcp, ataxiaTables = {}, {}
"""


def runtime(sources):
    """A Lua 5.1 runtime with the tracker loaded from `sources` (path -> file to dofile)."""
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    lua.globals().ROOT = ROOT.replace("\\", "/")
    lua.execute(SETUP)
    for f in FILES:
        ok = lua.eval("function(p) local ok, e = pcall(dofile, p) return ok and 'ok' or tostring(e) end")(sources[f])
        if ok != "ok":
            raise RuntimeError(f"{f}: {ok}")
    lua.execute("affConfigV3.enabled = true; affConfigV3.debugEcho = false")
    return lua


def sources_at(rev, tmp):
    out = {}
    for f in FILES:
        if rev is None:
            out[f] = os.path.join(ROOT, f).replace("\\", "/")
            continue
        text = subprocess.run(["git", "-C", ROOT, "show", f"{rev}:{f}"], stdin=subprocess.DEVNULL,
                              capture_output=True, check=True).stdout
        p = os.path.join(tmp, os.path.basename(f))
        with open(p, "wb") as fh:
            fh.write(text)
        out[f] = p.replace("\\", "/")
    return out


def events_of(path, cmap):
    with open(path, encoding="utf-8", errors="replace") as fh:
        meta, rows = om.parse_log(fh)
    name = meta["opponent"]
    if not name:
        return name, []
    pats = [(ch, om._compile(tpl, name)) for ch, tpl, _ in om.UNIVERSAL_LINES] + [("fitness", om._compile(FITNESS, name))]
    ev = []
    for row, t, kind, text in rows:
        if kind == "+tar":
            for aff in text.split():
                if aff != "curseward":
                    ev.append((row, t, "give", aff))
        elif kind == "|":
            for ch, p in pats:
                m = p.match(text)
                if m:
                    item = m.group(1) if m.groups() else None
                    if ch == "eat":
                        item = cmap.eat_item(item)
                    ev.append((row, t, ch, item))
                    break
    return name, ev


def replay(lua, events):
    """-> list of (row, channel, aff proved absent, p before)."""
    g = lua.globals()
    g.tAffs = lua.table()
    lua.execute("mock.reset(); resetStatesV3()")
    P = g.getAffProbabilityV3
    out = []
    for row, t, ch, item in events:
        g.NOW = t
        if ch == "give":
            g.applyAffV3(item)
            continue
        if ch == "sip":
            continue
        proved = PROOF.get(ch)
        if proved:
            out.append((row, ch, proved, float(P(proved))))
        if ch == "eat":
            g.targetAteWrapper(HERB[item]) if item in HERB else g.targetAteWrapper("none")
        elif ch == "smoke":
            g.onSmokeCureV3()
        elif ch == "apply":
            spot = {"torso": "body"}.get(item, item)
            g.proveAffAbsentV3("slickness")
            if spot in ("body", "skin", "head"):
                g.onSalveCureV3(spot)
        elif ch == "tree":
            g.onTargetTreeV3()
        elif ch == "focus":
            g.onTargetFocusV3()
        elif ch == "fitness":
            g.proveAffAbsentV3("weariness")
            g.removeAffV3("asthma")
            g.removeAffV3("weariness")
    return out


def score(rows):
    n = len(rows)
    miss = sum(1 for r in rows if r[3] >= 0.3)
    brier = sum(r[3] ** 2 for r in rows) / n if n else 0.0
    return n, miss, brier


def main(argv):
    if lupa is None:
        print("NOT RUN: needs lupa with Lua 5.1 (C:/Python314/python.exe has it)", file=sys.stderr)
        return 2
    before, show_rows, logs = BEFORE, False, []
    it = iter(argv)
    for a in it:
        if a == "--before":
            before = next(it)
        elif a == "--rows":
            show_rows = True
        else:
            logs.append(a)
    logs = logs or sorted(glob.glob(os.path.join(ROOT, "kb", "raw", "logs", "ours", "*.log")))
    cmap = om.CureMap()
    with tempfile.TemporaryDirectory(prefix="v3acc-") as tmp:
        old, new = runtime(sources_at(before, tmp)), runtime(sources_at(None, tmp))
        allo, alln, contested = [], [], []
        print(f"before = {before}, after = the working tree; p = V3's probability just before the proof line")
        print(f"{'log':42}{'proofs':>7}{'miss before':>12}{'miss after':>11}{'contested':>10}")
        for path in logs:
            name, ev = events_of(path, cmap)
            if not ev:
                continue
            a, b = replay(old, ev), replay(new, ev)
            allo += a
            alln += b
            c = [(x, y) for x, y in zip(a, b) if abs(x[3] - y[3]) > 1e-6]
            contested += [(os.path.basename(path),) + pair for pair in c]
            print(f"{os.path.basename(path):42}{len(a):>7}{score(a)[1]:>12}{score(b)[1]:>11}{len(c):>10}")
        for label, rows in (("before", allo), ("after", alln)):
            n, miss, brier = score(rows)
            print(f"ALL {label:6}: proofs {n}, miss (p >= 0.3) {miss} ({100.0 * miss / max(n, 1):.1f}%), Brier {brier:.4f}")
        kinds = {}
        for x, y in zip(allo, alln):
            d = kinds.setdefault(f"{x[1]}/{x[2]}", [0, 0, 0])
            d[0] += 1
            d[1] += x[3] >= 0.3
            d[2] += y[3] >= 0.3
        for k, (n, mo, mn) in sorted(kinds.items()):
            print(f"  all {k:28} n={n:4}  miss before {mo:3}  after {mn:3}")
        co = [x for _, x, _ in contested]
        cn = [y for _, _, y in contested]
        for label, rows in (("before", co), ("after", cn)):
            n, miss, brier = score(rows)
            print(f"CONTESTED {label:6}: rows {n}, miss {miss}, Brier {brier:.4f}")
        by = {}
        for _, x, y in contested:
            k = f"{x[1]}/{x[2]}"
            d = by.setdefault(k, [0, 0, 0])
            d[0] += 1
            d[1] += x[3] >= 0.3
            d[2] += y[3] >= 0.3
        for k, (n, mo, mn) in sorted(by.items()):
            print(f"  contested {k:22} n={n:3}  miss before {mo:3}  after {mn:3}")
        if show_rows:
            for log, x, y in contested:
                print(f"  {log}:{x[0]} {x[1]} proves no {x[2]}: p before {x[3]:.3f}, after {y[3]:.3f}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
