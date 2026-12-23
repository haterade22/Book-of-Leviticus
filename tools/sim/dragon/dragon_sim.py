"""dragon_sim.py -- the Dragon SOLO forks against victim classes, in the whole-fight engine (tools/sim/fight.lua with
tools/sim/dragon/dragon.lua), indoors and outdoors.

    C:/Python314/python.exe -B tools/sim/dragon/dragon_sim.py                       # every fork x victim, in and out
    C:/Python314/python.exe -B tools/sim/dragon/dragon_sim.py --fork zz --fork kf --seeds 300
    C:/Python314/python.exe -B tools/sim/dragon/dragon_sim.py --set horizon=90 --set devour_after=10 --set curse_every=5
    C:/Python314/python.exe -B tools/sim/dragon/dragon_sim.py --trace --fork kf --victim monk --seed 3 --out

R5 of docs/plans/all-classes-adaptive.md: every fork is simulated before it is built. The choice is the REAL module
src_new/scripts/levi_ataxia/levi/levi_scripts/dragon/001_Dragon_Kill_Routes.lua, loaded here; the fork `rag` ports the
old `rag` alias (rageblade/001-002). The victim is theorycraft's model (kb/sim/rules.json, through tools/pariah_sim.py
victim_model). A run is a MODEL, not a log: .claude/classes/dragon.md, "Kill routes (all)".
Output per cell: kill share, median seconds to the kill, and the kills by route (devour / darkshade).
"""
import argparse
import json
import os
import statistics
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, TOOLS)
import theorycraft as tc  # noqa: E402
import pariah_sim as ps  # noqa: E402

ROOT = tc.ROOT
DRAGON_LUA = os.path.join(HERE, "dragon.lua")
ROUTES_LUA = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "levi_scripts", "dragon",
                          "001_Dragon_Kill_Routes.lua")
# The darkshade clock the route module reads (R.darkKill): how long darkshade takes to kill in the room.
CLOCK_LUA = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "ataxia", "023_Darkshade_Clock.lua")
FORKS = ("rag", "zz", "kf")
VICTIMS = ("monk", "runewarden", "sentinel", "alchemist", "depthswalker", "priest")


def params():
    with open(os.path.join(HERE, "params.json"), encoding="utf-8") as fh:
        raw = json.load(fh)
    return {k: v["value"] for k, v in raw.items() if not k.startswith("_")}


class Sim:
    def __init__(self):
        self.engine = tc.Engine()
        lua = self.engine.lua
        with open(CLOCK_LUA, encoding="utf-8") as fh:
            lua.execute(fh.read())
        self.sun_kill = lua.globals().ataxiaDarkshade.KILL_SUN
        with open(ROUTES_LUA, encoding="utf-8") as fh:
            lua.execute(fh.read())
        self.R = lua.globals().dragonRoutes
        with open(DRAGON_LUA, encoding="utf-8") as fh:
            self.S = lua.execute(fh.read()).wire(self.engine.A, self.R)
        self.rules = tc.load_rules()
        self.p = params()

    def run(self, fork, name, seed, outdoors, horizon, dark=None, devour=None, curse_every=0.0, rend=None,
            curse_free=False):
        model, _fitness = ps.victim_model(self.rules, name)
        # `dark` moves the clock's daylight kill, so the route choice (R.closest) and the kill read the same number.
        self.engine.lua.globals().ataxiaDarkshade.KILL_SUN = dark if dark is not None else self.sun_kill
        opts = {"blocker": self.S.BLOCKER[name], "outdoors": outdoors,
                "darkshadeKill": self.R.darkKill(self.engine.table({"outdoors": True})),
                "devourAfter": devour if devour is not None else self.R.DEVOUR_AFTER,
                "rend": float(rend if rend is not None else self.R.REND), "curseDelay": float(self.R.CURSE_DELAY),
                "curseEvery": curse_every, "curseFree": bool(curse_free),
                "horizon": horizon}
        script = self.S.script(fork, self.engine.table(opts))
        start = {"t0": 0.0, "affs": [], "firstAt": 0.0, "defs": {"shield": False, "rebounding": False}}
        env = {"median": False, "clockDraw": "quantiles", "gap": 1.8, "gaps": {"give": self.p["give_gap"]}, "gapSd": 0,
               "gapFloor": None, "defences": {"shield": False, "rebounding": False}, "tree": "now",
               "treePick": "uniform", "tail": 0.5, "horizon": horizon + 5, "snap": False}
        out = self.engine.F.run(self.engine.table(start), script, self.engine.table(model), self.engine.table(env), seed)
        att = out.attacker
        res = {"dead": None, "by": None, "lock": None, "log": [], "routes": {}, "counts": {}}
        if att is not None:
            res["dead"], res["by"], res["lock"] = att.deadAt, att.killBy, att.firstLock
            res["log"] = list(tc.py(att.log) or [])
            res["routes"] = dict(tc.py(att.routes) or {})
            res["counts"] = dict(tc.py(att.counts) or {})
        return res


def cell(sim, fork, name, seeds, outdoors, horizon, **kw):
    kills, by, locks = [], {}, []
    for seed in seeds:
        r = sim.run(fork, name, seed, outdoors, horizon, **kw)
        if r["dead"] is not None and r["dead"] <= horizon:
            kills.append(r["dead"])
            by[r["by"]] = by.get(r["by"], 0) + 1
        if r["lock"] is not None:
            locks.append(r["lock"])
    return {"rate": len(kills) / len(seeds), "median": statistics.median(kills) if kills else None, "by": by,
            "lock": statistics.median(locks) if locks else None}


def fmt(c):
    med = "  -  " if c["median"] is None else "%5.1f" % c["median"]
    by = ",".join("%s %d" % (k[:4], v) for k, v in sorted(c["by"].items()))
    return "%3.0f%% %s %-16s" % (100 * c["rate"], med, by)


def main(argv=None):
    p = params()
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--fork", action="append", choices=FORKS)
    ap.add_argument("--victim", action="append", choices=VICTIMS)
    ap.add_argument("--seeds", type=int, default=int(p["seeds"]))
    ap.add_argument("--seed0", type=int, default=1)
    ap.add_argument("--where", choices=("in", "out", "both"), default="both")
    ap.add_argument("--set", action="append", default=[],
                    help="horizon=S, darkshade_kill=S, devour_after=S, curse_every=S, rend=S (a sensitivity), curse_free=1 (the curse on its own clock between rends, every curse_every s)")
    ap.add_argument("--trace", action="store_true", help="one fight's rounds (--seed)")
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--out", action="store_true", help="--trace outdoors")
    args = ap.parse_args(argv)
    over = {}
    for kv in args.set:
        k, _, v = kv.partition("=")
        over[k] = float(v)
    horizon = over.get("horizon", p["horizon"])
    kw = {"dark": over.get("darkshade_kill"), "devour": over.get("devour_after"),
          "curse_every": over.get("curse_every", 0.0), "rend": over.get("rend"),
          "curse_free": bool(over.get("curse_free", 0))}
    sim = Sim()
    forks = args.fork or list(FORKS)
    names = args.victim or list(VICTIMS)
    if args.trace:
        r = sim.run(forks[0], names[0], args.seed, args.out, horizon, **kw)
        for line in r["log"]:
            print(line)
        print("dead %s by %s, first truelock %s, routes %s" % (r["dead"], r["by"], r["lock"], r["routes"]))
        return 0
    seeds = list(range(args.seed0, args.seed0 + args.seeds))
    wheres = {"in": [False], "out": [True], "both": [False, True]}[args.where]
    print("Dragon solo forks, MODEL (UNCHECKED): kill share within %.0f s, median s, kills by route; %d seeds; "
          "darkshade kill %s s, devour %s s after the truelock, rend %s s, curse every %s s (0: each round)%s"
          % (horizon, args.seeds, kw["dark"] or sim.sun_kill, kw["devour"] or sim.R.DEVOUR_AFTER,
             kw["rend"] or sim.R.REND, kw["curse_every"], ", free-running" if kw["curse_free"] else ""))
    for outdoors in wheres:
        print("\n== %s ==" % ("OUTDOORS" if outdoors else "INDOORS"))
        print("%-13s" % "victim" + "".join("%-31s" % f for f in forks))
        means = {f: [] for f in forks}
        for name in names:
            row = "%-13s" % name
            for f in forks:
                c = cell(sim, f, name, seeds, outdoors, horizon, **kw)
                means[f].append(c["rate"])
                row += "%-31s" % fmt(c)
            print(row)
        print("%-13s" % "mean" + "".join("%-31s" % ("%3.0f%%" % (100 * statistics.mean(means[f]))) for f in forks))
    return 0


if __name__ == "__main__":
    sys.exit(main())
