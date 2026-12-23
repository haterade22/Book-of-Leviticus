"""serpent_sim.py -- the Serpent SOLO forks against victim classes, in the whole-fight engine (tools/sim/fight.lua with
tools/sim/serpent/serpent.lua), indoors and outdoors.

    C:/Python314/python.exe -B tools/sim/serpent/serpent_sim.py                       # every fork x victim, in and out
    C:/Python314/python.exe -B tools/sim/serpent/serpent_sim.py --fork zz --fork kf --seeds 300
    C:/Python314/python.exe -B tools/sim/serpent/serpent_sim.py --set horizon=90 --set darkshade_kill=27
    C:/Python314/python.exe -B tools/sim/serpent/serpent_sim.py --where out --set lightwall=1   # a lightwall in the room
    C:/Python314/python.exe -B tools/sim/serpent/serpent_sim.py --trace --fork kf --victim runewarden --seed 3 --out

R5 of docs/plans/all-classes-adaptive.md: every fork is simulated before it is built. The forks port serpent/002 as it
ships (tools/sim/serpent/serpent.lua says what is ported and what is left out); the route choice is the REAL module
src_new/scripts/levi_ataxia/levi/levi_scripts/serpent/004_Serpent_Kill_Routes.lua, loaded here. The victim is
theorycraft's model (kb/sim/rules.json, through tools/pariah_sim.py victim_model: class cures, a passive that takes
voyria first for the priest row). A run is a MODEL, not a log: .claude/classes/serpent.md, "Kill routes (all)".
Output per cell: kill share, median seconds to the kill, and the kills by route (execute / darkshade).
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
SERPENT_LUA = os.path.join(HERE, "serpent.lua")
ROUTES_LUA = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "levi_scripts", "serpent",
                          "004_Serpent_Kill_Routes.lua")
# The darkshade clock the route module reads (R.darkClock): how long darkshade takes to kill in the room.
CLOCK_LUA = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "ataxia", "023_Darkshade_Clock.lua")
FORKS = ("zz", "vv", "zzfree", "kf", "vvin", "vvkf", "zzad", "vvad")
# The victims with no shield or rebounding (the forks do not flay): pariah_sim's rows.
VICTIMS = ("monk", "runewarden", "sentinel", "alchemist", "depthswalker", "priest")
# Per-victim cure order (overnight 2026-12-17): the victim's priorities over the rules' prio.* (lower = cured sooner;
# priority picks the herb, inside a herb rule ssc.phi). "ours" is the rules as they are. MODEL CHOICES: they show how a
# fork does against a target whose order differs from ours; none is a measured opponent.
ORDERS = {
    "ours": {},
    "bloodroot-last": {"paralysis": 12, "slickness": 12},
    "kelp-first": {"asthma": 2, "clumsiness": 2, "weariness": 2},
    "goldenseal-first": {"stupidity": 1, "impatience": 1},
    "ginseng-first": {"darkshade": 1, "addiction": 1, "nausea": 1},
}
# The cure clocks a speed factor scales (--set speed=F: F < 1 cures faster).
SPEED_CLOCKS = ("eat", "smoke", "salve", "focus")
# The forks that read the opponent model (his eat clock, his unused class cure).
ADAPT_FORKS = ("zzad", "vvad")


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
        with open(ROUTES_LUA, encoding="utf-8") as fh:
            lua.execute(fh.read())
        self.R = lua.globals().serpentRoutes
        with open(SERPENT_LUA, encoding="utf-8") as fh:
            self.S = lua.execute(fh.read()).wire(self.engine.V, self.engine.A, self.R)
        self.rules = tc.load_rules()
        self.dstab = tc.clock(self.rules, "attack.cost.own.dstab")
        self.bite = tc.clock(self.rules, "attack.cost.own.bite")
        self.reapply = False
        self.clock_aware = True
        # The curare rule of the adaptive forks: 0 curare always first, 1 "last-first", 2 "literal" (serpentRoutes.kelpFirst).
        self.curare_rule = 1
        # A lightwall in the room (--set lightwall=1): the darkshade clock's 22 s, indoors too.
        self.lightwall = False
        # Pair across herbs (--set pair=0..5; serpent.lua, "PAIR ACROSS HERBS", says what each is): 0 the old second
        # venom, 5 the default that ships, 2 `srroutes pair strict`. Default 0 so the old tables of serpent.md stay
        # reproducible.
        self.pair = 0
        # --set phi_uniform=1: inside one herb every held affliction alike (kb/CONFLICTS.md #107, OURS), not ssc.phi.
        self.phi_uniform = False

    def kill_time(self, outdoors, dark=None):
        """The darkshade kill the route module reads: `dark` as the `srroutes darkshade` setting, else the clock."""
        g = self.engine.lua.globals()
        g.serpent = self.engine.table({"config": {"darkshadeKill": dark}}) if dark is not None else None
        view = self.engine.table({"outdoors": bool(outdoors), "lightwall": bool(self.lightwall)})
        return self.R.darkKill(view)

    def run(self, fork, name, seed, outdoors, horizon, dark=None, execute=None, order="ours", speed=1.0,
            noclasscure=False):
        model, fitness = ps.victim_model(self.rules, name)
        base_prio = dict(model["prio"])
        if self.phi_uniform:
            model["phi"] = "uniform"
        if ORDERS[order]:
            model["prio"] = dict(model["prio"], **ORDERS[order])
        if speed != 1.0:
            for ch in SPEED_CLOCKS:
                c = dict(model["clocks"][ch])
                for k in ("median", "min", "max", "p10", "p90", "sd"):
                    if k in c:
                        c[k] = c[k] * speed
                model["clocks"][ch] = c
        if noclasscure:
            # A victim that never uses its class cure; the adaptive forks' opponent model knows it (habit unused = 1).
            model["classcure"] = None
        # The adaptive forks read his eat clock as a confident opponent model would (the victim's median eat clock).
        eat = model["clocks"]["eat"]["median"] if fork in ADAPT_FORKS and self.clock_aware else None
        rule = {1: "last-first", 2: "literal"}.get(int(self.curare_rule)) if fork in ADAPT_FORKS else None
        opts = {"oppUnused": bool(noclasscure), "eatClock": eat, "curareRule": rule,
                "prio": {"paralysis": model["prio"].get("paralysis", 99), "asthma": model["prio"].get("asthma", 99)},"cls": ps.VICTIMS[name]["cls"].lower(), "fitness": fitness, "outdoors": outdoors,
                "darkshadeKill": self.kill_time(outdoors, dark) or 1e9, "lightwall": bool(self.lightwall),
                "executeAfter": execute if execute is not None else self.R.EXECUTE_AFTER,
                "dstab": self.dstab, "bite": self.bite, "horizon": horizon, "reapplyAfterCamus": self.reapply, "pair": self.pair,
                "basePrio": base_prio}
        script = self.S.script(fork, self.engine.table(opts))
        start = {"t0": 0.0, "affs": [], "firstAt": 0.0, "defs": {"shield": False, "rebounding": False}}
        env = {"median": False, "clockDraw": "quantiles", "gap": 1.8, "gaps": {}, "gapSd": 0, "gapFloor": None,
               "defences": {"shield": False, "rebounding": False}, "tree": "now", "treePick": "uniform",
               "tail": 0.5, "horizon": horizon + 5, "snap": False}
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
                    help="pair=0..5 (5 ships, 2 strict), phi_uniform=0|1, horizon=S, darkshade_kill=S, lightwall=0|1, execute_after=S, speed=F (cure clocks x F), noclasscure=1, waste=N, defer=S, clock=0|1, fast_curer=F, fast_below=S, curare=0|1|2")
    ap.add_argument("--order", choices=sorted(ORDERS), default="ours", help="the victims' cure order (ORDERS)")
    ap.add_argument("--trace", action="store_true", help="one fight's rounds (--seed)")
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--out", action="store_true", help="--trace outdoors")
    args = ap.parse_args(argv)
    over = {}
    for kv in args.set:
        k, _, v = kv.partition("=")
        over[k] = float(v)
    horizon = over.get("horizon", p["horizon"])
    kw = {"dark": over.get("darkshade_kill"), "execute": over.get("execute_after"), "order": args.order,
          "speed": over.get("speed", 1.0), "noclasscure": bool(over.get("noclasscure", 0))}
    sim = Sim()
    if "lock_round" in over:
        sim.R.LOCK_ROUND = over["lock_round"]
    if "waste" in over:
        sim.R.WASTE_ROUNDS = int(over["waste"])
    if "defer" in over:
        sim.R.DEFER_SECONDS = over["defer"]
    if "curare" in over:
        sim.curare_rule = int(over["curare"])
    if "clock" in over:
        sim.clock_aware = bool(over["clock"])
    if "fast_below" in over:
        sim.R.FAST_BELOW = over["fast_below"]
    if "fast_curer" in over:
        sim.R.FAST_CURER = over["fast_curer"]
    if "lightwall" in over:
        sim.lightwall = bool(over["lightwall"])
    if "pair" in over:
        sim.pair = int(over["pair"])
    if "phi_uniform" in over:
        sim.phi_uniform = bool(over["phi_uniform"])
    if "reapply" in over:
        sim.reapply = bool(over["reapply"])
    if "buffer" in over and not over["buffer"]:
        sim.R.BUFFER = sim.engine.table([])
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
    print("Serpent solo forks, MODEL (UNCHECKED): kill share within %.0f s, median s, kills by route; %d seeds; "
          "darkshade kill %s s outdoors%s, execute %s s after the truelock; order %s, cure speed x%.2f%s" % (horizon,
          args.seeds, sim.kill_time(True, kw["dark"]), ", a lightwall in the room" if sim.lightwall else "",
          kw["execute"] or sim.R.EXECUTE_AFTER, kw["order"], kw["speed"],
          ", no class cure" if kw["noclasscure"] else ""))
    print("pair across herbs %d (0 off, 5 the default that ships, 2 strict; serpent.lua); inside a herb: %s" % (
        sim.pair, "every held affliction alike" if sim.phi_uniform else "ssc.phi (the rule)"))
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
