#!/usr/bin/env python3
"""The Pariah forks against victim classes, in the whole-fight engine (tools/sim/fight.lua with tools/sim/pariah.lua).

    python -B tools/pariah_sim.py                      # three win tables (sand on, off, best), 3 seed sets of RUNS
    python -B tools/pariah_sim.py --runs 50 --fork adapt --victim runewarden --knob expose=alternate
    python -B tools/pariah_sim.py --sensitivity        # the decision model under each model choice (--fork X: X's)
    python -B tools/pariah_sim.py --trace --fork voyria --victim runewarden --seed 3   # one fight, its timeline
    python -B tools/pariah_sim.py --sanity             # the model against the three logged Pariah fights

The victim is theorycraft's model (tools/theorycraft.py build_model: kb/sim/rules.json), with three Pariah rules added
here: sandfever shuts focus, pyramides is cured only after paralysis, and a passive cure (voyria first) for the classes
that have one. Each number below has its row in tools/sim/sources.json. A run is a MODEL, not a log: the forks, the
decision model and what this does not model are in .claude/classes/pariah.md ("Kill routes", "The simulation").
"""
import argparse
import os
import statistics
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import theorycraft as tc  # noqa: E402

ROOT = tc.ROOT
PARIAH_LUA = os.path.join(ROOT, "tools", "sim", "pariah.lua")

RUNS = 200
HORIZON = 120.0
FORKS = ("voyria", "scourge", "lock", "adapt")
# For comparison: adaptv (phase 1, voyria-led), adapt1b (phase 1b, SCOURGE-led), kf (the route picked each moment by
# the kill factor), ginseng (SCOURGE behind a ginseng buffer), darkshade (the ginseng stack: VIRULENCE darkshade kept on
# behind the other ginseng afflictions; a kill only with --knob outdoors=true). .claude/classes/pariah.md, "Kill routes (all)".
# adapt3: the shipped ADAPT before the opponent model (phase 3), kept for the before/after table (--model).
# adaptr: ADAPT with a route by his order and a stall detector (research, not shipped; knob stall).
FORK_CHOICES = FORKS + ("adapt3", "adaptr", "adaptv", "adapt1b", "kf", "ginseng", "darkshade", "group")

# The victims: one row per defence type (.claude/classes/pariah.md, "The simulation"). cls is the class name of
# kb/sim/rules.json; shield: the victim keeps a shield up and raises it again; rebounding the same; passive: a cure that
# fires on its own and takes voyria first (kb/afflictions/class-cures.md:169-193); the Runewarden's is Dagaz, which the
# rules model already.
VICTIMS = {
    "monk": {"cls": "Monk", "note": "FITNESS, parry, limbs"},
    "runewarden": {"cls": "Runewarden", "note": "FITNESS + Dagaz (passive)"},
    "sentinel": {"cls": "Sentinel", "note": "FITNESS, parry"},
    "alchemist": {"cls": "Alchemist", "note": "SALT (stupidity)"},
    "depthswalker": {"cls": "Depthswalker", "note": "ACCELERATE (recklessness)"},
    # Priest stands for every class whose only class cure is a passive (Apostate, Bard, Jester, Occultist, Paladin):
    # the victim model is the same for each.
    "priest": {"cls": "Priest", "note": "passive healing, tree", "passive": True},
    "magi": {"cls": "Magi", "note": "passive harmony + shield", "passive": True, "shield": True},
    "serpent": {"cls": "Serpent", "note": "shield, rebounding, SHRUGGING", "shield": True, "rebounding": True,
                "shrugging": True},
}
# The passive cure's period for a class whose passive no log measures: "about every 10 seconds"
# (kb/afflictions/class-cures.md:22). A MODEL CHOICE of its spread.
PASSIVE_PERIOD = {"median": 10.0, "sd": 0.5, "min": 9.0, "max": 11.0}
# Victim cure orders: "ours" is the package's priority table (rules prio.*), "haemo-first" a victim that eats haemophilia
# and thinned blood before anything (the learned order of tools/opponent_model.py would be read in here).
# "defence": OUR Pariah defence set as the victim (pariahDefence, algedonic_defense/001: every plague and haemophilia to
# 4 behind paralysis 3; the set raises plagues only with two held, a MODEL simplification: always). It measures the
# delay the set buys against ADAPT, not the tree and shield in the voyria window (the victim model has no such reaction).
ORDERS = ("ours", "haemo-first", "defence", "bloodroot-last", "kelp-first", "goldenseal-first", "ginseng-first")
DEFENCE_PRIO = 4


def profile(name):
    if name in tc.VICTIMS:
        return tc.profile(name)
    return {"name": name, "cls": VICTIMS[name]["cls"], "logger": None, "items": "herb"}


def victim_model(rules, name, order="ours"):
    model, _used = tc.build_model(rules, profile(name))
    model["blockedAlso"] = {"focus": ["sandfever"]}
    model["curedAfter"] = {"pyramides": "paralysis"}
    row = VICTIMS[name]
    if row.get("passive") and not model["dagaz"]:
        model["dagaz"] = {"period": dict(PASSIVE_PERIOD), "first": "voyria"}
    if not model["labelBlocker"] and row.get("passive"):
        model["labelBlocker"] = "voyria"
    if order == "haemo-first":
        model["prio"] = dict(model["prio"], haemophilia=1, scytherus=1)
    elif order == "defence":
        raised = {a: min(model["prio"].get(a, 99), DEFENCE_PRIO)
                  for a in ("pyramides", "flushings", "rebbies", "sandfever", "mycalium", "haemophilia", "scytherus")}
        model["prio"] = dict(model["prio"], **raised)
    elif order != "ours":
        # The Serpent table's orders (tools/sim/serpent/serpent_sim.py ORDERS), so the pair tables have the same columns.
        sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "sim"))
        import pair_rule
        model["prio"] = dict(model["prio"], **pair_rule.orders()[order])
    fitness = row["cls"] in tc.value(rules, "class.fitness")["classes"]
    return model, fitness


# The knobs of one run (all MODEL CHOICES or sensitivities; .claude/classes/pariah.md, "The simulation"):
#   order  the victim's cure order (ORDERS); horizon; sat: SCOURGE may follow the trace in one moment (the log) or not
#   (AB); lat: LATENCY before SCORPION ("scorpion", the logged order) or in the SERPENT's moment ("serpent"); sand "on"
#   or "off"; expose "chain" (Reyl's log) or "alternate"; paid "never", "mixed" or "always"; hides: LATENCY keeps voyria
#   from a passive or tree (UNVERIFIED); damage: stings hurt and the victim heals; leave: the victim's chance to leave
#   at each of our moments.
#   incurable: voyria is incurable from the second ACCELERATE (MAINTAINER'S WORD, 2026-12-17; default on); accel2:
#   "moment" (one ACCELERATE a moment, as logged) or "double" (two in the first moment after voyria, the second paid).
#   lat "none": no LATENCY (pariah/001 against a passive-cure class in v4.7.717).
#   outdoors: the fight is outdoors, so darkshade held "dark" seconds kills (ANOTHER PLAYER, 2026-12-17: about 60 s by day
#   with no lightwall, 22 s with one; the record: "Stay outside too long and you will surely die"). Default off: indoors
#   darkshade is pressure.
#   mates: a groupmate lands one truelock affliction every N seconds (0: none; a crude MODEL of a group, sensitivity only).
#   blind: the ATTACKER does not know the victim's order (it stings by the package's order, "ours", and never takes
#   the voyria route by order; live: ataxiaOpponent not confident). Default off: the attacker knows the order from
#   learn s on (0 = from the first moment, the UPPER BOUND of what the opponent model can give).
#   stall: the stall detector of ADAPTR (research): traces that landed with no new low of the route's kill factor
#   before the route switches (0 = off). herb: ADAPT stings the plague whose HERB he eats last (a plague goes with the
#   soonest held affliction of its herb); false = by the plague's own rank, as ADAPT3.
KNOBS = {"order": "ours", "horizon": HORIZON, "sat": True, "lat": "scorpion", "sand": "on", "expose": "chain",
         "paid": "never", "hides": False, "damage": False, "leave": 0.0,
         "incurable": True, "accel2": "moment", "outdoors": False, "dark": 60.0, "mates": 0.0,
         "blind": False, "learn": 0.0, "stall": 8.0, "herb": True, "reorder": False, "pairHerbs": True}
# The three seed sets of a table: RUNS seeds each, starting here.
SEED_SETS = (1, 1001, 2001)
# SHRUGGING, the Serpent's class cure (kb/raw/abadmin/venom_shrugging_1277.txt: 1.60 s of equilibrium, usable
# paralysed; kb/afflictions/class-cures.md: one affliction, blocked by weariness); its 10 s cooldown is WIKI
# (kb/classes/serpent.md:148). BASE costs: the opponent's artefacts are not known.
SHRUG = {"eq": 1.6, "lockout": 10.0}


def knobs(**over):
    k = dict(KNOBS)
    for key, v in over.items():
        if key not in k:
            raise SystemExit("pariah_sim: no knob %r" % key)
        k[key] = v
    return k


def add_shrugging(model):
    model["classcure"] = {"kind": "shrugging", "cures": "one", "count": 1, "blocked_by": ["weariness"],
                          "lockout": {"median": SHRUG["lockout"], "sd": 0, "min": SHRUG["lockout"]},
                          "needs_bal": False, "needs_eq": True, "spends_bal": False, "spends_eq": SHRUG["eq"]}


class Sim:
    def __init__(self):
        self.engine = tc.Engine()
        with open(PARIAH_LUA, encoding="utf-8") as fh:
            self.P = self.engine.lua.execute(fh.read()).wire(self.engine.V)
        self.rules = tc.load_rules()

    def run(self, fork, name, seed, **over):
        k = knobs(**over)
        model, fitness = victim_model(self.rules, name, k["order"])
        row = VICTIMS[name]
        if row.get("shrugging"):
            add_shrugging(model)
        model_lua = self.engine.table(model)
        default_prio, _ = victim_model(self.rules, name, "ours")
        script = self.P.script(fork, self.engine.table({
            "fitness": fitness, "scourgeAfterTrace": k["sat"], "latencyOrder": k["lat"], "sand": k["sand"],
            "exposeRule": k["expose"], "paid": k["paid"], "latencyHides": k["hides"], "damage": k["damage"],
            "leaveP": k["leave"], "incurable": k["incurable"], "accel2": k["accel2"],
            "outdoors": k["outdoors"], "darkshadeKill": k["dark"], "mates": k["mates"],
            "blocker": model.get("labelBlocker"), "blind": k["blind"], "learnAt": k["learn"],
            "defaultPrio": self.engine.table(default_prio["prio"]), "stall": k["stall"], "herbAware": k["herb"],
            "reorder": k["reorder"], "pairHerbs": k["pairHerbs"]}))
        shield, rebounding = bool(row.get("shield")), bool(row.get("rebounding"))
        start = {"t0": 0.0, "affs": [], "firstAt": 0.0, "defs": {"shield": shield, "rebounding": rebounding}}
        env = {"median": False, "clockDraw": "quantiles", "gap": 1.8, "gaps": {}, "gapSd": 0, "gapFloor": None,
               "defences": {"shield": shield, "rebounding": rebounding}, "tree": "now", "treePick": "uniform",
               "tail": 0.5, "horizon": k["horizon"], "snap": False, "pariahHorizon": k["horizon"]}
        out = self.engine.F.run(self.engine.table(start), script, model_lua, self.engine.table(env), seed)
        att = out.attacker
        res = {"dead": None, "by": None, "lock": None, "true": out.trueAt, "soft": out.softAt, "log": [], "counts": {}}
        if att is not None:
            res["dead"], res["by"], res["lock"] = att.deadAt, att.killBy, att.lockAt
            res["log"] = list(tc.py(att.log) or [])
            res["counts"] = dict(tc.py(att.counts) or {})
        return res


def q(values, p):
    vs = sorted(values)
    if not vs:
        return None
    k = min(len(vs) - 1, max(0, int(round(p * (len(vs) - 1)))))
    return vs[k]


def fmt(x):
    return "  -  " if x is None else "%5.1f" % x


def cell(sim, fork, name, seeds, **over):
    kills, locks, trues, by = [], [], [], {}
    for seed in seeds:
        r = sim.run(fork, name, seed, **over)
        if r["dead"] is not None:
            kills.append(r["dead"])
            by[r["by"]] = by.get(r["by"], 0) + 1
        if r["lock"] is not None:
            locks.append(r["lock"])
        if r["true"] is not None:
            trues.append(r["true"])
    runs = len(seeds)
    # p90 over ALL runs: a run with no kill counts as past the horizon ("-" when under 90% killed).
    p90 = q(kills + [float("inf")] * (runs - len(kills)), 0.9)
    return {"rate": len(kills) / runs, "median": statistics.median(kills) if kills else None,
            "p90": None if p90 == float("inf") else p90, "lock": statistics.median(locks) if locks else None,
            "true": statistics.median(trues) if trues else None, "by": by, "n": runs}


def seeds_of(start, runs):
    return list(range(start, start + runs))


def better(a, b):
    """The better of two cells: kill share first, then the lower median time to kill."""
    ka = (a["rate"], -(a["median"] if a["median"] is not None else 1e9))
    kb = (b["rate"], -(b["median"] if b["median"] is not None else 1e9))
    return a if ka >= kb else b


def spread(cells):
    """Median and [min-max] over the seed sets: kill share and median time to kill."""
    rates = [c["rate"] for c in cells]
    meds = [c["median"] for c in cells if c["median"] is not None]
    r = "%3.0f%% [%2.0f-%3.0f]" % (100 * statistics.median(rates), 100 * min(rates), 100 * max(rates))
    m = ("%5.1f [%4.1f-%4.1f]" % (statistics.median(meds), min(meds), max(meds))) if meds else "  -   [   -    ]"
    return r + " " + m


def tables3(sim, forks, names, runs, seed_sets, **over):
    """Three tables (sand on, sand off, the better of the two per victim and seed set), each cell over the seed sets."""
    got = {}
    for mode in ("on", "off"):
        for f in forks:
            for n in names:
                got[(mode, f, n)] = [cell(sim, f, n, seeds_of(s0, runs), **dict(over, sand=mode)) for s0 in seed_sets]
    for f in forks:
        for n in names:
            got[("best", f, n)] = [better(a, b) for a, b in zip(got[("on", f, n)], got[("off", f, n)])]
    k = knobs(**over)
    lines = ["MODEL: %d seeds x %d seed sets %s a cell, horizon %.0f s; knobs %s. Each cell: KILL share median [min-max over"
             " the sets], then median TTK (s) median [min-max]." % (runs, len(seed_sets), list(seed_sets), k["horizon"],
                                                                     {x: v for x, v in k.items() if x != "sand"})]
    for mode, title in (("on", "SAND ON (ETERNITY first)"), ("off", "SAND OFF"),
                        ("best", "BEST (per victim and seed set, the better of on and off)")):
        lines.append("")
        lines.append(title)
        lines.append("%-13s" % "victim" + "".join(" | %-31s" % f.upper() for f in forks))
        for n in names:
            lines.append("%-13s" % n + "".join(" | %-31s" % spread(got[(mode, f, n)]) for f in forks))
        if mode == "best":
            # The sand verdict of the last fork in the table (ADAPT in the default table).
            last = forks[-1]
            picks = []
            for n in names:
                ons = sum(1 for a, b in zip(got[("on", last, n)], got[("off", last, n)]) if better(a, b) is a)
                picks.append("%s on %d/%d" % (n, ons, len(seed_sets)))
            lines.append("%s, sets where sand won: " % last.upper() + ", ".join(picks))
    return lines


# The sensitivity rows of the decision model (ADAPT), each against the base knobs.
SENSITIVITY = (
    ("base (sand on, logged LATENCY order, chain exposure)", {}),
    ("exposure every second trace off sand ('alternate')", {"expose": "alternate"}),
    ("sand off", {"sand": "off"}),
    ("sand off + alternate exposure", {"sand": "off", "expose": "alternate"}),
    ("LATENCY in the SERPENT's moment", {"lat": "serpent"}),
    ("LATENCY hides voyria from passive and tree", {"hides": True}),
    ("paid stings: mixed", {"paid": "mixed"}),
    ("paid stings: always", {"paid": "always"}),
    ("sting damage + victim healing", {"damage": True}),
    ("victim leaves (5% a moment)", {"leave": 0.05}),
    ("victim leaves (15% a moment)", {"leave": 0.15}),
    ("SCOURGE waits a balance (AB)", {"sat": False}),
    ("victim eats haemophilia/thin blood first", {"order": "haemo-first"}),
    ("voyria stays curable (no incurable rule)", {"incurable": False}),
    ("two ACCELERATEs in the first moment", {"accel2": "double"}),
    ("no LATENCY (pariah/001 v4.7.717 vs passive)", {"lat": "none"}),
    ("no LATENCY, SCOURGE waits a balance", {"lat": "none", "sat": False}),
)


def sensitivity(sim, names, runs, seed_sets, fork="adapt"):
    lines = ["SENSITIVITY of %s: %d seeds x %d sets per cell; KILL median [min-max], TTK median [min-max]" % (
        fork.upper(), runs, len(seed_sets))]
    lines.append("%-50s" % "variant" + "".join(" | %-27s" % n for n in names))
    for label, over in SENSITIVITY:
        row = "%-50s" % label
        for n in names:
            row += " | %-27s" % spread([cell(sim, fork, n, seeds_of(s0, runs), **over) for s0 in seed_sets])
        lines.append(row)
    return lines


# The group comparison: groupmates every N seconds (0: our Pariah alone). Kill share, median TTK and median time to the
# engine's TRUE label (kb_replay.is_true), each the median over the seed sets.
GROUP_MATES = (0.0, 3.0, 1.5)


def group_table(sim, names, runs, seed_sets, **over):
    lines = ["GROUP: %d seeds x %d sets; each cell KILL%% / median TTK / median TRUE (s); mates = a groupmate's truelock"
             " affliction every N s (a crude MODEL); knobs %s" % (runs, len(seed_sets), over)]
    for mates in GROUP_MATES:
        lines.append("mates %.1f" % mates)
        for f in ("group", "lock", "adapt"):
            row = "  %-6s" % f
            for n in names:
                cells = [cell(sim, f, n, seeds_of(s0, runs), **dict(over, mates=mates)) for s0 in seed_sets]
                rate = statistics.median([c["rate"] for c in cells])
                meds = [c["median"] for c in cells if c["median"] is not None]
                trues = [c["true"] for c in cells if c["true"] is not None]
                row += " | %s %3.0f%% %5s %5s" % (n[:6], 100 * rate, fmt(statistics.median(meds)) if meds else "  -  ",
                                               fmt(statistics.median(trues)) if trues else "  -  ")
            lines.append(row)
    return lines


# THE OPPONENT MODEL, before and after (phase 4, 2026-12-18). Rows: the victim's order x what the attacker knows; columns
# the victims. ADAPT3 is the shipped round before the model; ADAPT the round after it (route by his order, stall
# detector). "blind" = the model is not confident (the package's order); "learned@N" = confident from N s on.
MODEL_ROWS = (
    ("ours", {"blind": True}), ("ours", {"learn": 0.0}),
    ("haemo-first", {"blind": True}), ("haemo-first", {"learn": 15.0}), ("haemo-first", {"learn": 0.0}),
)


def model_table(sim, names, runs, seed_sets, forks=("adapt3", "adapt"), **over):
    lines = ["OPPONENT MODEL: %d seeds x %d sets; each cell KILL median [min-max], TTK median [min-max]; knobs %s"
             % (runs, len(seed_sets), over)]
    lines.append("%-34s" % "fork / victim order / knowledge" + "".join(" | %-27s" % n for n in names))
    for f in forks:
        for order, know in MODEL_ROWS:
            label = "blind" if know.get("blind") else "learned@%.0f" % know.get("learn", 0.0)
            row = "%-34s" % ("%s / %s / %s" % (f.upper(), order, label))
            for n in names:
                row += " | %-27s" % spread([cell(sim, f, n, seeds_of(s0, runs), **dict(over, order=order, **know))
                                            for s0 in seed_sets])
            lines.append(row)
    return lines


def trace_one(sim, fork, name, seed, **over):
    r = sim.run(fork, name, seed, **over)
    lines = ["%s vs %s, seed %d: dead %s by %s, lock %s, true %s" % (fork, name, seed, r["dead"], r["by"], r["lock"],
                                                                     r["true"])]
    lines += ["  " + x for x in r["log"]]
    return lines


# The three logged Pariah fights (kb/combat/pariah.md, "The three fights"): a Runewarden (Claes, Dagaz) killed by voyria at
# 40.4 s and 52.4 s after the Pariah's first trace, and by SCOURGE at 145.0 s.
LOGGED = {"voyria": (40.4, 52.4), "scourge": (145.0,)}


def sanity(sim, runs, seed0):
    lines = ["SANITY: the model against the three logged Pariah fights (victim Claes, a Runewarden with Dagaz; the"
             " runewarden profile takes her eat clock). The logs are ANOTHER PLAYER's (Talo laid sand, Reyl did not)."]
    seeds = seeds_of(seed0, runs)
    for fork, over in (("voyria", {"sand": "on"}), ("voyria", {"sand": "on", "hides": True}),
                       ("scourge", {"sand": "off"}), ("adapt", {"sand": "on"})):
        c = cell(sim, fork, "runewarden", seeds, horizon=180.0, **over)
        lines.append("  %-8s %-30s model: kill %3.0f%%, TTK median %s p90 %s | logged %s" % (
            fork, over, 100 * c["rate"], fmt(c["median"]), fmt(c["p90"]),
            ", ".join("%.1f" % x for x in LOGGED.get(fork, ())) or "-"))
    r = sim.run("voyria", "runewarden", seed0, horizon=180.0)
    traces = sum(v for k, v in r["counts"].items() if k.startswith("trace"))
    eqs = sum(v for k, v in r["counts"].items() if not k.startswith("trace") and k not in ("voyria sipped",))
    lines.append("  one voyria run: %d traces, %d swarm/blood commands (logged: 16 traces and 9 commands in Vr, 21 and 13"
                 " in WKu)" % (traces, eqs))
    return lines


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--runs", type=int, default=RUNS)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--fork", choices=FORK_CHOICES, action="append")
    ap.add_argument("--victim", choices=sorted(VICTIMS), action="append")
    ap.add_argument("--knob", action="append", default=[], metavar="NAME=VALUE",
                    help="a knob of KNOBS, e.g. --knob expose=alternate --knob damage=true")
    ap.add_argument("--trace", action="store_true", help="one fight's timeline (the first --fork and --victim)")
    ap.add_argument("--sanity", action="store_true")
    ap.add_argument("--sensitivity", action="store_true")
    ap.add_argument("--group", action="store_true", help="the group round (lock first) against ADAPT, LOCK: kill, TTK, TRUE")
    ap.add_argument("--model", action="store_true",
                    help="the opponent model before (ADAPT3) and after (ADAPT): victim order x blind/learned")
    args = ap.parse_args(argv)
    over = {}
    for kv in args.knob:
        name, _, val = kv.partition("=")
        cur = KNOBS.get(name)
        if isinstance(cur, bool):
            over[name] = val.lower() in ("1", "true", "yes", "on")
        elif isinstance(cur, float):
            over[name] = float(val)
        else:
            over[name] = val
    sim = Sim()
    forks = tuple(args.fork or FORKS)
    names = tuple(args.victim or VICTIMS)
    if args.trace:
        out = trace_one(sim, forks[0], names[0], args.seed, **over)
    elif args.sanity:
        out = sanity(sim, args.runs, args.seed)
    elif args.model:
        out = model_table(sim, names, args.runs, SEED_SETS, forks=tuple(args.fork or ("adapt3", "adapt")), **over)
    elif args.group:
        out = group_table(sim, names, args.runs, SEED_SETS, **over)
    elif args.sensitivity:
        out = sensitivity(sim, names, args.runs, SEED_SETS, fork=forks[0] if args.fork else "adapt")
    else:
        out = tables3(sim, forks, names, args.runs, SEED_SETS, **over)
    print("\n".join(out))
    return 0


if __name__ == "__main__":
    sys.exit(main())
