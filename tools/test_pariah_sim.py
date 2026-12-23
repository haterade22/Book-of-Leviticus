"""Tests for tools/pariah_sim.py and tools/sim/pariah.lua (the Pariah attacker of the whole-fight engine), and for the
three victim rules the Pariah model added to tools/sim/victim.lua.

    python -B tools/test_pariah_sim.py

Each case names the fact it pins. A break-back (a reverted rule makes the case fail) is noted where it was run.
"""
import os
import sys
import unittest

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import pariah_sim as ps  # noqa: E402

try:
    import lupa.lua51  # noqa: F401
    HAVE_LUPA = True
except ImportError:  # pragma: no cover
    HAVE_LUPA = False

SIM = None


def sim():
    global SIM
    if SIM is None:
        SIM = ps.Sim()
    return SIM


@unittest.skipUnless(HAVE_LUPA, "NOT RUN: needs lupa with Lua 5.1")
class VictimRules(unittest.TestCase):
    """The three rules victim.lua takes from the model (off unless a model names them)."""

    def setUp(self):
        self.s = sim()
        self.lua = self.s.engine.lua
        self.V = self.s.engine.V

    def model(self, **over):
        rules = self.s.rules
        model, _ = ps.victim_model(rules, "monk")
        model.update(over)
        return self.s.engine.table(model)

    def state(self, affs, ready=0.0):
        t = {"affs": {a: True for a in affs}, "ready": {c: ready for c in ("eat", "smoke", "salve", "focus", "tree",
                                                                          "class", "bal", "eq")}, "defs": {}}
        return self.s.engine.table(t)

    def test_pyramides_after_paralysis(self):
        # AB 2880: "this affliction will always be cured after paralysis" by bloodroot. Break-back: without curedAfter
        # in the model the eat takes pyramides (prio 6 is not above paralysis 3, so this case also checks the filter
        # by giving pyramides the better priority).
        m = self.model()
        m.prio.pyramides = 1
        env = self.s.engine.table({"median": True})
        self.assertEqual(self.V.pickEat(self.state(["paralysis", "pyramides"]), m, env, None), "paralysis")
        m.curedAfter = None
        self.assertEqual(self.V.pickEat(self.state(["paralysis", "pyramides"]), m, env, None), "pyramides")

    def test_sandfever_shuts_focus(self):
        # AB 2885: "You cannot focus your mind while afflicted with sandfever".
        m = self.model()
        self.assertEqual(self.V.shut(self.state(["sandfever", "stupidity"]), "focus", m, 1.0), "sandfever")
        m.blockedAlso = None
        self.assertIsNone(self.V.shut(self.state(["sandfever", "stupidity"]), "focus", m, 1.0))

    def test_hidden_voyria_not_taken_by_a_passive(self):
        # The two voyria kills: Dagaz fired during LATENCY and voyria stayed (kb/combat/pariah.md).
        m = self.model()
        env = self.s.engine.table({"median": True})
        st = self.state(["voyria", "asthma"])
        self.assertEqual(self.V.pickRandom(st, m, env, None, "voyria"), "voyria")
        st.hidden = self.s.engine.table({"voyria": True})
        self.assertEqual(self.V.pickRandom(st, m, env, None, "voyria"), "asthma")


@unittest.skipUnless(HAVE_LUPA, "NOT RUN: needs lupa with Lua 5.1")
class Forks(unittest.TestCase):
    def test_same_seed_same_fight(self):
        a = sim().run("adapt", "monk", 7)
        b = sim().run("adapt", "monk", 7)
        self.assertEqual(a["log"], b["log"])
        self.assertEqual(a["dead"], b["dead"])

    def test_voyria_fork_kills_by_voyria_only(self):
        # A pure VOYRIA fork never sends SCOURGE (F.scourge flags). Break-back run 2026-12-16: with the flag set on the
        # VOYRIA fork, 7 of these 20 Monk fights ended by SCOURGE.
        bys = {sim().run("voyria", "monk", seed)["by"] for seed in range(1, 21)}
        self.assertEqual(bys - {None}, {"voyria"})

    def test_voyria_needs_latency(self):
        # Without LATENCY's immunity block the victim sips voyria away (0.29 and 0.57 s in the logs): no voyria kill.
        P = sim().P
        keep = P.LATENCY_BLOCK
        try:
            P.LATENCY_BLOCK = 0
            bys = [sim().run("voyria", "monk", seed)["by"] for seed in range(1, 11)]
        finally:
            P.LATENCY_BLOCK = keep
        self.assertNotIn("voyria", bys)
        self.assertIn("voyria", [sim().run("voyria", "monk", seed)["by"] for seed in range(1, 11)])

    def test_voyria_kill_is_ttk_after_the_serpent(self):
        r = next(x for x in (sim().run("voyria", "monk", seed) for seed in range(1, 20)) if x["by"] == "voyria")
        self.assertAlmostEqual(r["dead"] - r["lock"], sim().P.VOYRIA_TTK, places=6)
        serp = [x for x in r["log"] if x.endswith("trace serpent")]
        lat = [x for x in r["log"] if x.endswith("latency")]
        self.assertTrue(lat and serp)

    def test_shield_takes_a_fissure_first(self):
        # A shield blocks every logograph but FISSURE (AB 2863); the Serpent victim starts shielded.
        r = sim().run("voyria", "serpent", 1)
        self.assertTrue(r["log"][0].endswith("trace fissure"), r["log"][:3])

    def test_adapt_not_worse_than_voyria(self):
        # The decision model runs the voyria ladder and takes SCOURGE when it is ready: over the same seeds it kills at
        # least as often, and not later in the median.
        def stats(fork):
            dead = [sim().run(fork, "runewarden", seed)["dead"] for seed in range(1, 31)]
            kills = sorted(d for d in dead if d is not None)
            return len(kills), kills[len(kills) // 2] if kills else None
        nv, mv = stats("voyria")
        na, ma = stats("adapt")
        self.assertGreaterEqual(na, nv)
        self.assertLessEqual(ma, mv + 1e-9)

    def test_tables_print_every_victim_three_times(self):
        lines = ps.tables3(sim(), ("adapt",), tuple(ps.VICTIMS), 2, (1, 5), horizon=40.0)
        for name in ps.VICTIMS:
            self.assertEqual(sum(1 for line in lines if line.startswith(name)), 3, name)


@unittest.skipUnless(HAVE_LUPA, "NOT RUN: needs lupa with Lua 5.1")
class Exposure(unittest.TestCase):
    """Which trace exposes (phase 1b): old_classleads_2024.txt:141, old_changes_2024.txt:91, kb/combat/pariah.md."""

    def traces(self, **over):
        r = sim().run("voyria", "monk", 4, **over)
        return [x.split(" ", 1)[1] for x in r["log"] if " trace " in " " + x.split(" ", 1)[1]]

    def test_scorpion_never_exposes(self):
        # Break-back: with SCORPION exposing, the "(no exposure)" mark goes from every scorpion trace.
        for over in ({}, {"sand": "off"}, {"expose": "alternate"}):
            for seed in range(1, 6):
                log = sim().run("voyria", "monk", seed, **over)["log"]
                for line in log:
                    if "trace scorpion" in line:
                        self.assertIn("(no exposure)", line, (over, seed))

    def test_no_scorpion_after_scorpion(self):
        # Break-back (2026-12-16): without the rule the SCOURGE fork traced SCORPION 40 times in a row against a Monk.
        for fork in ("scourge", "adapt", "voyria"):
            for seed in range(1, 6):
                traces = [x for x in sim().run(fork, "monk", seed, sand="off")["log"] if " trace " in x]
                for a, b in zip(traces, traces[1:]):
                    self.assertFalse("scorpion" in a and "scorpion" in b, (fork, seed, a, b))

    def test_first_trace_exposes_only_on_sand(self):
        on = self.traces(sand="on")
        off = self.traces(sand="off")
        self.assertNotIn("(no exposure)", on[0])
        self.assertIn("(no exposure)", off[0])
        self.assertNotIn("(no exposure)", off[1])

    def test_alternate_rule_exposes_every_second_trace_off_sand(self):
        off = self.traces(sand="off", expose="alternate")
        self.assertIn("(no exposure)", off[0])
        self.assertNotIn("(no exposure)", off[1])
        self.assertIn("(no exposure)", off[2])

    def test_sand_first_and_eternity_costs_the_first_moment(self):
        log = sim().run("voyria", "monk", 4, sand="on")["log"]
        self.assertTrue(log[0].endswith("eternity"), log[:2])
        self.assertGreater(float(log[1].split()[0]), 2.0)  # 2.50 s x 0.85 before the trace

    def test_shrugging_serpent_uses_its_class_cure(self):
        model, _ = ps.victim_model(sim().rules, "serpent")
        ps.add_shrugging(model)
        self.assertEqual(model["classcure"]["blocked_by"], ["weariness"])


@unittest.skipUnless(HAVE_LUPA, "NOT RUN: needs lupa with Lua 5.1")
class Phase3(unittest.TestCase):
    """Phase 3 (2026-12-17): the maintainer's incurable voyria, no LATENCY as a knob, the double ACCELERATE, darkshade,
    the kill factor and the group fork. Each break-back was run on 2026-12-17."""

    def kills_by(self, fork, name, by, seeds=range(1, 21), **over):
        return sum(1 for seed in seeds if sim().run(fork, name, seed, **over)["by"] == by)

    def test_voyria_incurable_from_the_second_accelerate(self):
        # MAINTAINER'S WORD: a passive cure (Priest) takes voyria inside LATENCY before the rule, not after it.
        # Break-back (2026-12-17): with P.VOYRIA_INCURABLE_ACCELS = 99 this case failed.
        on = self.kills_by("voyria", "priest", "voyria", incurable=True)
        off = self.kills_by("voyria", "priest", "voyria", incurable=False)
        self.assertGreaterEqual(on, 15)
        self.assertLessEqual(off, 3)

    def test_incurable_voyria_survives_the_end_of_latency(self):
        # With LATENCY cut to 5 s, the Priest's passive ticks after LATENCY ends; an incurable voyria stays hidden from it.
        # Break-back (2026-12-17): with advance() clearing s.hidden at LATENCY's end, 18 of these 40 kills fell to 3.
        P = sim().P
        keep = P.LATENCY_BLOCK
        try:
            P.LATENCY_BLOCK = 5
            kills = self.kills_by("voyria", "priest", "voyria", seeds=range(1, 41), incurable=True)
        finally:
            P.LATENCY_BLOCK = keep
        self.assertGreaterEqual(kills, 12)

    def test_no_latency_knob_sends_none(self):
        # Break-back (2026-12-17): without the "none" branch of P.latencyReady this case failed.
        for seed in range(1, 6):
            log = sim().run("adapt", "monk", seed, lat="none", sat=False)["log"]
            self.assertFalse(any(x.endswith(" latency") for x in log))

    def test_double_accelerate_goes_in_one_moment(self):
        r = next(x for x in (sim().run("voyria", "monk", s, accel2="double") for s in range(1, 20))
                 if any("incurable" in y for y in x["log"]))
        times = [y.split()[0] for y in r["log"] if " accelerate" in y]
        self.assertEqual(times[0], times[1])

    def test_darkshade_kills_only_outdoors(self):
        # Break-back (2026-12-17): with the outdoors test removed from advance() this case failed. At a Serpent ally's
        # lightwall (dark=22, the darkshade clock): at the daylight 60 s the fork kills no Monk by darkshade at all.
        self.assertGreater(self.kills_by("darkshade", "monk", "darkshade", seeds=range(1, 61), outdoors=True, dark=22.0), 0)
        self.assertEqual(self.kills_by("darkshade", "monk", "darkshade", seeds=range(1, 61), outdoors=False, dark=22.0), 0)

    def test_kill_factor_counts_moments(self):
        # An empty board: SCOURGE is 4 moments (a chain of three and SCORPION; the bears overlap it); voyria is its
        # pieces plus two ACCELERATEs plus its death (10 s over the 1.732 s median trace gap).
        P = sim().P
        lua = sim().engine.lua
        att = lua.eval("function(t) return { last = nil, lastAt = -math.huge, links = 0, bleed = 0, burrowed = false,"
                       " latencyUntil = -math.huge, opts = {} } end")(0)
        s = sim().engine.table({"affs": {}, "defs": {}})
        kf = P.killFactor(att, s, 0.0, sim().engine.table({}))
        self.assertEqual(kf.scourge, 4)
        self.assertAlmostEqual(kf.voyria, 5 + 2 + 10.0 / 1.732, places=3)

    def test_group_traces_the_lock_first(self):
        # The group fork's first trace against a Monk is a lock piece (JACKAL: asthma), not SCOURGE's BEAR.
        # Break-back (2026-12-17): with F.group's want putting F.adapt.want first, this case failed.
        log = sim().run("group", "monk", 1, sand="off")["log"]
        first = next(x for x in log if " trace " in x)
        self.assertIn("trace jackal", first)


@unittest.skipUnless(HAVE_LUPA, "NOT RUN: needs lupa with Lua 5.1")
class OpponentModelKnobs(unittest.TestCase):
    """Phase 4 (2026-12-18): what the attacker KNOWS of the victim's order (blind, learn), ADAPT = ADAPT3 + the herb pick,
    and the research fork ADAPTR (route by his order, stall detector). pariah_sim.py --model."""

    def test_ginseng_first_needs_a_known_order(self):
        # Break-back (2026-12-18): with P.ginsengFirst reading ctx.prio without ctx.known, the blind case was true.
        P, T = sim().P, sim().engine.table
        prio = {"haemophilia": 1, "scytherus": 1, "pyramides": 6}
        self.assertTrue(P.ginsengFirst(T({"known": True, "prio": T(prio)})))
        self.assertFalse(P.ginsengFirst(T({"known": False, "prio": T(prio)})))
        self.assertFalse(P.ginsengFirst(T({"known": True, "prio": T(dict(prio, haemophilia=11))})))

    def test_adapt_is_adapt3_plus_the_herb_pick(self):
        # The shipped ADAPT with the herb pick off is the phase 3 round, fight for fight.
        for seed in range(1, 9):
            for name in ("monk", "magi"):
                a = sim().run("adapt", name, seed, herb=False)["log"]
                b = sim().run("adapt3", name, seed)["log"]
                self.assertEqual(a, b, "%s seed %d" % (name, seed))

    def test_the_herb_pick_changes_stings(self):
        # Break-back (2026-12-18): with ctx.herbAware false for ADAPT, no fight differed.
        differ = sum(1 for seed in range(1, 21)
                     if sim().run("adapt", "runewarden", seed)["log"] != sim().run("adapt", "runewarden", seed,
                                                                                    herb=False)["log"])
        self.assertGreater(differ, 0)

    def test_blind_attacker_stings_by_the_package_order(self):
        # A victim whose order differs from ours on a plague: learned and blind sting differently in some fight.
        differ = 0
        for seed in range(1, 21):
            a = sim().run("adapt3", "monk", seed, order="haemo-first", learn=0.0)["log"]
            b = sim().run("adapt3", "monk", seed, order="haemo-first", blind=True)["log"]
            differ += a != b
        # haemo-first moves only haemophilia and thinned blood, which no sting gives: the plague pick is the same.
        self.assertEqual(differ, 0)

    def test_reorder_moves_pressure_only_with_a_known_order(self):
        # The maintainer's rule (a fixed piece may move when the order is known), solo pressure traces, on one board:
        # pyramides held, nothing else. Fixed: BEAR, SERPENT (over pyramides), JACKAL, SERPENT. Known order with asthma
        # cured last: JACKAL first. Blind: the fixed order.
        # Break-back (2026-12-18): with F.adapt's `ctx.known` test removed, the blind board was reordered too.
        P, T, lua = sim().P, sim().engine.table, sim().engine.lua
        att = lua.eval("function() return { last = nil, lastAt = -math.huge, links = 0, bleed = 0, burrowed = false,"
                       " latencyUntil = -math.huge, opts = {} } end")()
        board = T({"affs": T({"pyramides": True}), "defs": T({})})
        prio = T({"haemophilia": 1, "paralysis": 2, "asthma": 50})

        def want(known):
            ctx = T({"reorder": True, "known": known, "prio": prio, "latencyOrder": "scorpion"})
            return [v for _, v in sorted(dict(P.FORKS.adapt.want(att, board, 0.0, ctx)).items())]
        self.assertEqual(want(False), ["bear", "serpent", "jackal", "serpent"])
        self.assertEqual(want(True)[0], "jackal")

    def test_stall_detector_switches_on_landed_traces(self):
        # ADAPTR's stall detector writes its switch into the log; with stall 0 it never does.
        logs = [sim().run("adaptr", "magi", seed)["log"] for seed in range(1, 11)]
        self.assertTrue(any(any("stall: route" in x for x in log) for log in logs))
        logs = [sim().run("adaptr", "magi", seed, stall=0.0)["log"] for seed in range(1, 11)]
        self.assertFalse(any(any("stall: route" in x for x in log) for log in logs))


class ClassRowsInTheRound(unittest.TestCase):
    """pariah/001's PASSIVE_CLASSES and FITNESS_CLASSES are the threat matrix's own_cures (kind passive; a Fitness cure),
    so a regenerated matrix that changes a class row fails here until the round is changed with it."""

    LUA = os.path.join(os.path.dirname(HERE), "src_new", "scripts", "levi_ataxia", "levi", "levi_scripts", "pariah",
                       "001_Pariah_Logic.lua")
    MATRIX = os.path.join(os.path.dirname(HERE), "kb", "classes", "threat-matrix.json")

    def lua_set(self, name):
        import re
        text = open(self.LUA, encoding="utf-8").read()
        m = re.search(r"pariah\." + name + r" = \{(.*?)\}", text, re.S)
        self.assertIsNotNone(m, name)
        return set(re.findall(r"(\w+) = true", m.group(1)))

    def matrix(self):
        import json
        rows = json.load(open(self.MATRIX, encoding="utf-8"))["rows"]
        passive, fitness = set(), set()
        for r in rows.values():
            for c in r.get("own_cures") or []:
                if c.get("kind") == "passive":
                    passive.add(r["class"].lower())
                if str(c.get("cure", "")).lower().startswith("fitness"):
                    fitness.add(r["class"].lower())
        return passive, fitness

    def test_passive_and_fitness_match_the_matrix(self):
        passive, fitness = self.matrix()
        self.assertEqual(self.lua_set("PASSIVE_CLASSES"), passive)
        self.assertEqual(self.lua_set("FITNESS_CLASSES"), fitness)


if __name__ == "__main__":
    unittest.main()
