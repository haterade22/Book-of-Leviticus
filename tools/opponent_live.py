#!/usr/bin/env python3
"""Replay the LIVE opponent model (ataxia/ataxia/014_Opponent_Model.lua, under lupa) over fight logs, check that it
learns what the offline learner (tools/opponent_model.py) learns from the same lines, and score its predictions.

    python -B tools/opponent_live.py [<log> ...]     # default: every log in kb/raw/logs/ours
    python -B tools/opponent_live.py --json          # the same, as JSON

Per log it prints:
  PARITY   the votes (strong and weak, per channel), draws, landings, repeats, unexplained cures, blocker contradictions,
           ambiguous groups and the eat gaps of the live module against the offline Learner on the same events
           (`extract_events` with no delivery: both read the tracker's `+tar` rows, as the live module reads its
           "tar afflicted" event). Any difference is a FAIL.
  PREDICT  top-1 of each scored eat or apply (the held afflictions span more than the herb or spot he used): did the
           learned order (MODEL) or the prior ataxia_defaultCuringPrios (DEFAULT) name an affliction that this cure
           could take? `fresh` learns from this log only; `carried` keeps what earlier logs of the same name taught
           (logs in name order = date order), as the saved file does live.
All numbers are OURS (our logs) and come from this run; nothing is simulated.

Exit status: 0 = parity on every log, 1 = a difference, 2 = NOT RUN (no lupa).
"""
import glob
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import opponent_model as om  # noqa: E402

try:
    import lupa.lua51 as lupa
except ImportError:
    lupa = None

DATA = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "ataxia", "ataxia", "013_Opponent_Data.lua")
MODEL = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "ataxia", "ataxia", "014_Opponent_Model.lua")
PRIOS = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "ataxia", "ataxia", "001_Default_Curing_Prios.lua")
LOGS = os.path.join(ROOT, "kb", "raw", "logs", "ours")

STUBS = r"""
ataxiaTemp = {}
__clock = 0
getEpoch = function() return __clock end
getMudletHomeDir = function() return "__no_such_dir__/opponent-live" end
function __lines(t) local out = {} for k, v in pairs(t or {}) do out[#out + 1] = k end return out end
"""


def runtime():
    if lupa is None:
        return None
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    lua.execute(STUBS)
    for p in (PRIOS, DATA, MODEL):
        with open(p, encoding="utf-8") as f:
            lua.execute(f.read())
    return lua


def to_py(v):
    """A Lua table to dicts (string keys) or lists (1..n keys)."""
    if v is None or isinstance(v, (int, float, str, bool)):
        return v
    keys = list(v.keys())
    if keys and all(isinstance(k, int) for k in keys) and sorted(keys) == list(range(1, len(keys) + 1)):
        return [to_py(v[k]) for k in sorted(keys)]
    return {k: to_py(v[k]) for k in keys}


def feed(lua, meta, rows, cls):
    """Replay one log into the live module: `|` lines and `+tar` landings, in row order, at the row's time."""
    g = lua.globals()
    name = meta["opponent"]
    g.target = name
    O = g.ataxiaOpponent
    if cls:
        O.setClass(name, cls, "header")
    for _, t, kind, text in rows:
        g.__clock = t
        if kind == "|":
            O.onLine(text)
        elif kind == "+tar":
            affs = text.split()
            if affs:
                O.onGive(lua.table_from(affs))
        elif kind == "!tar":
            # "!tar <kind> <afflictions taken back>" (misc_scripts/026, ataxia/017 "tar blocked").
            parts = text.split()
            if parts:
                O.onBlocked(name, parts[0], lua.table_from(parts[1:]))
    return O.state(name)


def offline(layers, meta, rows, fight_gap):
    cls, how = om.detect_class(meta, rows, layers.class_rows, layers.class_skills)
    if cls:
        crow = layers.rows_for(cls)
    else:
        seen = set()
        pats = [(r, om._compile(r["line"], meta["opponent"])) for r in layers.class_rows if r["line"]]
        for _, _, kind, text in rows:
            if kind == "|":
                seen |= {r["name"] for r, p in pats if p.match(text)}
        crow = [r for r in layers.class_rows if r["name"] in seen]
    ex = om.extract_events(meta, rows, layers.cmap, crow, cls, None)
    # The live module starts a new fight after FIGHT_GAP s with no landing or cure of his (his afflictions are gone);
    # a log is one fight to the learner. So the events are cut at the same gaps, one Learner per fight, summed.
    fights, last = [[]], None
    for e in ex["events"]:
        if last is not None and e["t"] - last > fight_gap:
            fights.append([])
        fights[-1].append(e)
        last = e["t"]
    learners = [om.Learner(layers.cmap, layers.universal, crow).run(evs) for evs in fights]
    L = learners[0]
    for M in learners[1:]:
        for k in L.votes:
            for ch, d in M.votes[k].items():
                for p, v in d.items():
                    tv = L.votes[k].setdefault(ch, {}).setdefault(p, {"n": 0, "rows": []})
                    tv["n"] += v["n"]
        for ch, d in M.draws.items():
            for a, n in d.items():
                L.draws.setdefault(ch, {})[a] = L.draws.setdefault(ch, {}).get(a, 0) + n
        L.gives += M.gives
        L.redundant += M.redundant
        L.unexplained += M.unexplained
        L.violations += M.violations
        L.ambiguous += M.ambiguous
        L.lives += M.lives
    gaps = {}
    for M in learners:
        for ch, ts in M.uses.items():
            gaps.setdefault(ch, []).extend(round(b - a, 3) for a, b in zip(ts, ts[1:]) if b - a <= 60.0)
    gaps = {ch: sorted(v) for ch, v in gaps.items()}
    return cls, L, gaps


def votes_py(L):
    return {k: {ch: {f"{a}>{b}": v["n"] for (a, b), v in d.items()} for ch, d in L.votes[k].items() if d}
            for k in ("strong", "weak")}


def votes_lua(st):
    v = to_py(st["votes"]) or {}
    out = {}
    for k in ("strong", "weak"):
        out[k] = {ch: {p: int(n) for p, n in d.items()} for ch, d in (v.get(k) or {}).items() if d}
    return out


def compare(L, gaps, st):
    """-> list of differences (empty = parity)."""
    diffs = []
    vp, vl = votes_py(L), votes_lua(st)
    if vp != vl:
        diffs.append(f"votes: offline {vp} live {vl}")
    dp = {ch: dict(d) for ch, d in L.draws.items() if d}
    dl = {ch: {a: int(n) for a, n in d.items()} for ch, d in (to_py(st["draws"]) or {}).items() if d}
    if dp != dl:
        diffs.append(f"draws: offline {dp} live {dl}")
    for field, py in (("gives", L.gives), ("redundant", L.redundant), ("unexplained", len(L.unexplained)),
                      ("violations", len(L.violations)), ("ambiguous", len(L.ambiguous))):
        if int(st[field]) != py:
            diffs.append(f"{field}: offline {py} live {int(st[field])}")
    gl = sorted(to_py(st["gaps"]["eat"]) or []) if st["gaps"]["eat"] else []
    if [round(x, 3) for x in gl] != gaps.get("eat", []):
        diffs.append(f"eat gaps: offline {gaps.get('eat', [])} live {gl}")
    lived = sorted(k for k in to_py(st["lived"]) or {}) if st["lived"] else []
    lp = sorted({lf["aff"] for lf in L.lives})
    if lived != lp:
        diffs.append(f"lived: offline {lp} live {lived}")
    return diffs


def score(st):
    s = to_py(st["score"]) or {}
    return {"n": int(s.get("n", 0)), "model": int(s.get("model", 0)), "default": int(s.get("default", 0))}


def main(argv):
    as_json = "--json" in argv
    paths = [a for a in argv if not a.startswith("--")] or sorted(glob.glob(os.path.join(LOGS, "*.log")))
    if lupa is None:
        print("NOT RUN: opponent_live needs lupa with Lua 5.1 (C:/Python314/python has it)")
        return 2
    layers = om.Layers()
    carried = runtime()
    out, fails, before = [], 0, {}
    for p in paths:
        with open(p, encoding="utf-8", errors="replace") as f:
            meta, rows = om.parse_log(f)
        if not meta.get("opponent"):
            continue
        lua = runtime()
        cls, L, gaps = offline(layers, meta, rows, float(lua.globals().ataxiaOpponent.FIGHT_GAP))
        st = feed(lua, meta, rows, cls)
        lua.globals().ataxiaOpponent.endFight(meta["opponent"])
        diffs = compare(L, gaps, st) if st is not None else (["live: no state"] if L.gives or L.uses else [])
        fresh = score(st) if st is not None else {"n": 0, "model": 0, "default": 0}
        cst = feed(carried, meta, rows, cls)
        carried.globals().ataxiaOpponent.endFight(meta["opponent"])
        prev = before.get(meta["opponent"], {"n": 0, "model": 0, "default": 0})
        tot = score(cst) if cst is not None else dict(prev)
        car = {k: tot[k] - prev[k] for k in tot}
        before[meta["opponent"]] = tot
        conf = carried.globals().ataxiaOpponent.confident(meta["opponent"])
        row = {"log": os.path.basename(p), "opponent": meta["opponent"], "class": cls,
               "strong": sum(n for d in votes_py(L)["strong"].values() for n in d.values()),
               "weak": sum(n for d in votes_py(L)["weak"].values() for n in d.values()),
               "parity": not diffs, "diffs": diffs, "fresh": fresh, "carried": car,
               "confident_after": bool(conf[0]) if isinstance(conf, tuple) else bool(conf)}
        fails += bool(diffs)
        out.append(row)
    tot = {k: {"n": 0, "model": 0, "default": 0} for k in ("fresh", "carried")}
    for r in out:
        for k in tot:
            for f in ("n", "model", "default"):
                tot[k][f] += r[k][f]
    if as_json:
        print(json.dumps({"logs": out, "total": tot, "parity_fails": fails}, indent=1))
    else:
        print("OURS: the live module against the offline learner, and top-1 predictions (MODEL = learned order, DEFAULT = prior)")
        print(f"{'log':34} {'opponent':12} {'class':12} {'votes':>9} {'parity':7} {'fresh M/D/n':>12} {'carried M/D/n':>14} conf")
        for r in out:
            f, c = r["fresh"], r["carried"]
            print(f"{r['log']:34} {r['opponent']:12} {str(r['class'] or '-'):12} {r['strong']:>5}+{r['weak']:<3} "
                  f"{'OK' if r['parity'] else 'FAIL':7} {f['model']:>3}/{f['default']}/{f['n']:<6} {c['model']:>4}/{c['default']}/{c['n']:<7} "
                  f"{'yes' if r['confident_after'] else 'no'}")
            for d in r["diffs"]:
                print("    " + d[:400])
        for k in tot:
            t = tot[k]
            print(f"TOTAL {k}: MODEL {t['model']} of {t['n']}, DEFAULT {t['default']} of {t['n']}")
        print(f"parity: {len(out) - fails} of {len(out)} logs")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
