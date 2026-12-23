#!/usr/bin/env python3
"""Tests for tools/parry_sim.py and the limb-swing parser it shares with tools/opponent_model.py and
tools/pvp_scorecard.py: the parse of his blades (parried, bypassed, landed), his response to a parry,
the ports of 002/003 (stand, auto), THREAT-MIXED, his policies and the simulator.

    python -B tools/test_parry_sim.py
"""
import contextlib
import io
import json
import os
import re
import shutil
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opponent_model as om  # noqa: E402
import parry_sim as ps  # noqa: E402
import pvp_scorecard as sc  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HEAD = ("# LEVI fight log | version 4.7.698 | started 2026-12-16 08:59:48 | opponent Bob | our class Apostate | "
        "attacked by Runewarden | rounds raw\n")
P = "P H: Full, M: High, E: Full, W: High cexkdb-"


def log(*rows):
    return om.parse_log(io.StringIO(HEAD + "\n".join(rows) + "\n"))


def jab(t, limb):
    return f"{t} | Lightning-quick, Bob jabs your {limb} with a scimitar."


def perceive(t, limb, pct=7.9):
    return f"{t} | As Bob carves into you, you perceive that he has dealt {pct}% damage to your {limb}."


# Swing 1 at the head, parried; swing 2 at the left leg, landed; swing 3 at the right leg, landed after a nausea bypass.
ROWS = [
    "09:00:00.000 +def parrying (head)",
    jab("09:00:01.000", "head"),
    "09:00:01.000 | You parry the attack with a deft manoeuvre.",
    f"09:00:01.001 {P}",
    jab("09:00:03.000", "left leg"),
    perceive("09:00:03.000", "left leg"),
    f"09:00:03.001 {P}",
    "09:00:04.000 +aff nausea",
    "09:00:04.500 +def parrying (right leg)",
    "09:00:05.000 | Bob bats your weak attempt to defend against his attack aside.",
    jab("09:00:05.000", "right leg"),
    perceive("09:00:05.000", "right leg"),
    f"09:00:05.001 {P}",
]


class Parser(unittest.TestCase):
    def test_outcomes_of_each_swing(self):
        sw = om.limb_swings(*log(*ROWS))
        self.assertEqual([(s["limb"], s["outcome"]) for s in sw],
                         [("head", "parried"), ("left leg", "hit"), ("right leg", "bypassed")])
        self.assertEqual(sw[1]["blades"][0]["pct"], 7.9)
        self.assertEqual(sw[2]["blades"][0]["bypass"], "nausea")
        self.assertIn("nausea", sw[2]["blades"][0]["affs"])
        self.assertEqual(sw[2]["parry"], "right leg")

    def test_response_classifies_same_mirror_other(self):
        r = om.limb_response(om.limb_swings(*log(*ROWS)))
        self.assertEqual((r["after"]["parried"]["n"], r["after"]["parried"]["other"]), (1, 1))   # head -> left leg
        self.assertEqual((r["after"]["hit"]["n"], r["after"]["hit"]["mirror"]), (1, 1))         # left leg -> right leg
        self.assertEqual(r["into_parry"], {"n": 2, "at_parry": 1})

    def test_a_pair_more_than_ten_seconds_apart_is_not_a_response(self):
        rows = [jab("09:00:01.000", "head"), f"09:00:01.001 {P}", jab("09:00:20.000", "head"), f"09:00:20.001 {P}"]
        self.assertEqual(om.limb_response(om.limb_swings(*log(*rows)))["after"]["hit"]["n"], 0)

    def test_unaimed_blades_are_swings_without_a_limb(self):
        rows = ["09:00:01.000 | Bob slashes into you with a scimitar!", f"09:00:01.001 {P}"]
        sw = om.limb_swings(*log(*rows))
        self.assertEqual((len(sw), sw[0]["limb"], sw[0]["outcome"]), (1, None, "unaimed"))

    def test_another_systems_echo_without_times(self):
        lines = ["You will now attempt to parry attacks to your right leg.",
                 "Agathon: Dsl right leg -> You", "You parry the attack with a deft manoeuvre.",
                 "[B|-] H:5895|94% M:5697|97%",
                 "Agathon: Dsl left leg -> You", "My Left leg: 6.9% [+6.9%]"]
        sw = om.limb_swings_text(lines)
        self.assertEqual([(s["limb"], s["outcome"], s["parry"]) for s in sw],
                         [("right leg", "parried", "right leg"), ("left leg", "hit", "right leg")])
        self.assertEqual(om.limb_response(sw)["after"]["parried"]["mirror"], 1)

    def test_the_learned_layer_carries_the_response(self):
        meta, rows = log(*ROWS)
        m = om.learn_opponent([(meta, rows)], om.Layers())
        self.assertEqual(m["limb_response"]["aimed_swings"], 3)
        self.assertEqual(m["limb_response"]["after"]["parried"]["other"], 1)


class LimbNumbers(unittest.TestCase):
    """pvp_scorecard.LimbState = self_limb_tracking/002 (ataxia_raiseLimbDamage, ataxia_selfHitsToBreak)."""

    def test_twelve_hits_of_seven_nine_is_one_from_break(self):
        st = sc.LimbState()
        for _ in range(11):
            st.hit("head", 7.9)
        self.assertEqual(st.hits_to_break("head"), 2)
        st.hit("head", 7.9)
        self.assertEqual(st.hits_to_break("head"), 1)

    def test_one_hit_cannot_pass_one_hundred_and_no_hit_uses_twelve_five(self):
        st = sc.LimbState()
        self.assertEqual(st.hits_to_break("torso"), 8)          # ceil(100 / 12.5)
        st.hit("torso", 95)
        st.hit("torso", 20)
        self.assertEqual(st.dmg["torso"], 100.0)

    def test_reset_after_one_hundred_eighty_seconds(self):
        st = sc.LimbState()
        st.hit("head", 50, t=0.0)
        st.tick(179.0)
        self.assertEqual(st.dmg["head"], 50)
        st.tick(180.0)
        self.assertEqual(st.dmg["head"], 0)


def state(route=("head", "left leg", "right leg"), d=7.9, b=2):
    return ps.State(route, d, b)


def hit(st, limb, n):
    for _ in range(n):
        st.limbs.hit(limb, st.d)


class OurPolicies(unittest.TestCase):
    def test_stand_picks_a_random_leg_from_none_then_holds_it(self):
        st = state()
        self.assertEqual(ps.our_stand(st), {"left leg": 0.5, "right leg": 0.5})     # 003:147-151, limb "none"
        st.parry = "right leg"
        self.assertEqual(ps.our_stand(st), {"right leg": 1.0})

    def test_stand_moves_to_the_head_at_three_hits_left(self):
        st = state()
        st.parry = "right leg"
        hit(st, "head", 9)                      # 71.1%: 4 hits left -> moderate? no: 4 > 3 -> minor 1 < leg 2
        self.assertEqual(ps.our_stand(st), {"right leg": 1.0})
        hit(st, "head", 1)                      # 79.0%: 3 hits left -> moderate 4 > leg 2
        self.assertEqual(ps.our_stand(st), {"head": 1.0})

    def test_auto_focus_rules(self):
        self.assertEqual(ps.detect_focus(["head"]), None)
        self.assertEqual(ps.detect_focus(["head", "head"]), "head")
        self.assertEqual(ps.detect_focus(["head", "head", "left leg", "right leg"]), "legs")   # legs are checked first
        st = state()
        st.hist = ["head", "head"]
        hit(st, "head", 2)
        self.assertEqual(ps.our_auto(st), {"head": 1.0})       # minor 1 + head bias 2 > legs 0

    def test_auto_history_counts_each_landed_blade_and_each_parry_once(self):
        # 003's history is fed by perceive lines, and since v4.7.416 by the PvP parry line (highlighting/027).
        spec = {"route": ["head"], "d": 7.9, "blades": 2, "sequence": ["head"] * 3}
        st_hist = []
        orig = ps.State.__init__

        def spy(self, *a, **k):
            orig(self, *a, **k)
            st_hist.append(self)
        ps.State.__init__ = spy
        try:
            ps.run("follow", "a replay", spec, 0)
        finally:
            ps.State.__init__ = orig
        st = st_hist[0]
        landed = sum(1 for o in st.outcomes if o != "parried")
        self.assertEqual(len(st.hist), min(6, landed * 2 + len(st.outcomes) - landed))

    def test_waterfill_is_a_distribution_and_equalises(self):
        q = ps.waterfill({"head": 1.0, "left leg": 1.0, "right leg": 1.0})
        for v in q.values():
            self.assertAlmostEqual(v, 1 / 3)
        q = ps.waterfill({"head": 1.0, "left leg": 1 / 6, "right leg": 1 / 6})
        self.assertAlmostEqual(sum(q.values()), 1.0)
        self.assertAlmostEqual(q["head"], 1 - (2 / 13))
        # his payoff (1 - q) v is the same on every limb the parry covers
        pay = {l: (1 - q[l]) * v for l, v in {"head": 1.0, "left leg": 1 / 6, "right leg": 1 / 6}.items()}
        self.assertAlmostEqual(pay["head"], pay["left leg"])

    def test_mixed_is_never_deterministic(self):
        st = state()
        hit(st, "head", 10)
        d = ps.our_mixed(st)
        self.assertAlmostEqual(sum(d.values()), 1.0)
        for l in st.route:
            self.assertGreaterEqual(d[l], ps.EPSILON / 3 - 1e-9)
        self.assertGreater(d["head"], d["left leg"])

    def test_learned_need_follows_his_targets(self):
        st = state()
        st.targets = ["head"] * 6
        n = ps.learned_need(st)
        self.assertAlmostEqual(sum(n.values()) / 3, 1.0)
        self.assertGreater(n["head"], n["left leg"])


class HisPolicies(unittest.TestCase):
    def test_follower_hits_the_limb_we_leave(self):
        st = state()
        st.targets = ["head", "left leg", "right leg"]
        st.parries = ["x", "head", "left leg"]           # our parry followed his last hit twice
        st.parry = "left leg"
        st.outcomes = ["hit"] * 3
        self.assertEqual(ps.his_follower(st, {}, None, {}), "left leg")

    def test_best_response_is_never_parried_by_follow(self):
        r = ps.run("follow", "f best", {"route": ["head", "left leg", "right leg"], "d": 7.9, "blades": 2}, 0)
        self.assertEqual(r["parried"], 0)

    def test_a_pure_head_hammer_is_held_by_stand(self):
        r = ps.run("stand", "a replay", {"route": ["head", "left leg", "right leg"], "d": 7.9, "blades": 2,
                                          "sequence": ["head"]}, 0)
        self.assertIsNone(r["first"])
        self.assertGreater(r["parried"], 0)

    def test_a_shut_parry_gives_the_no_parry_floor(self):
        spec = {"route": ["head", "left leg", "right leg"], "d": 7.9, "blades": 2, "bypass": 1.0}
        for our in ps.OUR:
            self.assertEqual(ps.run(our, "e bypass", spec, 3)["first"], 6)     # ceil(12 hits / 2 blades)

    def test_learned_policy_repeats_when_he_always_did(self):
        resp = {"after": {"hit": {"n": 5, "same": 5, "mirror": 0, "other": 0},
                          "parried": {"n": 5, "same": 0, "mirror": 5, "other": 0}}}
        st = state()
        st.targets, st.outcomes = ["left leg"], ["parried"]
        self.assertEqual(ps.his_learned(st, {}, __import__("random").Random(1), {"response": resp}), "right leg")
        st.outcomes = ["hit"]
        self.assertEqual(ps.his_learned(st, {}, __import__("random").Random(1), {"response": resp}), "left leg")


DWC = ["head", "left leg", "right leg"]


def spec(**k):
    base = {"route": list(DWC), "d": 7.9, "blades": 2, "clock": 2.0}
    base.update(k)
    return base


class Review(unittest.TestCase):
    """The review of 054bcdc1: labelled statistics, a fair route, the switching cost, stronger opponents."""

    def test_cells_carry_mean_p10_and_min_and_the_report_names_them(self):
        tab = ps.table(spec(), seeds=20, ours=["stand", "mixed"], hiss=["f best", "a replay"])
        c = tab[("mixed", "f best")]
        self.assertLessEqual(c["first_min"], c["first_p10"])
        self.assertLessEqual(c["first_p10"], c["first_mean"])
        # a deterministic pair has one outcome: stand against the best response, every seed alike
        s = tab[("stand", "f best")]
        self.assertEqual(s["first_min"], s["first_mean"])
        txt = ps.report(dict(ps.default_spec(), d=7.9), tab, 20)
        for word in ("mean / p10 / min over seeds", "his route", "our assumed route", "d=7.9", "lag"):
            self.assertIn(word, txt)

    def test_stand_starts_from_none_on_a_random_leg(self):
        firsts = {ps.run("stand", "c rotator", spec(), s)["parries"][0] for s in range(20)}
        self.assertEqual(firsts, {"left leg", "right leg"})

    def test_lag_of_one_swing_uses_the_swing_before(self):
        r0 = ps.run("follow", "c rotator", spec(lag=0), 1)
        r1 = ps.run("follow", "c rotator", spec(lag=1), 1)
        for k in range(2, 8):
            self.assertEqual(r0["parries"][k], r0["targets"][k - 1])
            self.assertEqual(r1["parries"][k], r1["targets"][k - 2])

    def test_with_lag_he_reads_the_parry_that_will_hold(self):
        # A lag delays our change, and he sees what holds at his swing: a rule he can read is still never parried.
        for his in ("f best", "j look2"):
            self.assertEqual(ps.run("follow", his, spec(lag=1), 0)["parried"], 0, his)

    def test_half_a_swing_of_lag_delays_some_switches(self):
        r = ps.run("follow", "c rotator", spec(lag=0.5), 4)
        on_time = sum(1 for k in range(1, 12) if r["parries"][k] == r["targets"][k - 1])
        self.assertTrue(0 < on_time < 11, on_time)

    def test_lag_costs_a_switching_policy(self):
        a = ps.table(spec(lag=0), seeds=200, ours=["mixed+"], hiss=["f best"])[("mixed+", "f best")]["first_mean"]
        b = ps.table(spec(lag=1), seeds=200, ours=["mixed+"], hiss=["f best"])[("mixed+", "f best")]["first_mean"]
        self.assertNotEqual(a, b)

    def test_a_wrong_assumed_route_blinds_mixed_but_not_mixed_plus(self):
        sp = spec(route=["torso", "left arm", "right arm"], assumed=list(DWC))
        self.assertEqual(ps.run("mixed", "b follower", sp, 0)["parried"], 0)
        self.assertGreater(ps.table(sp, seeds=50, ours=["mixed+"], hiss=["b follower"])[("mixed+", "b follower")]["parried_mean"], 0)

    def test_feint_hits_off_route_limbs(self):
        r = ps.run("stand", "h feint", spec(), 0)
        self.assertTrue(any(t not in DWC for t in r["targets"]))

    def test_hammer_commits_through_parries(self):
        r = ps.run("follow", "i hammer", spec(), 2)
        first = r["targets"][0]
        n = next((i for i, t in enumerate(r["targets"]) if t != first), len(r["targets"]))
        self.assertGreater(n, 6)                               # six landed swings prep it; parried ones do not count

    def test_lookahead_is_never_parried_by_a_rule_it_can_read(self):
        for his in ("j look2", "k look3"):
            r = ps.run("follow", his, spec(), 0)
            self.assertEqual(r["parried"], 0, his)
            self.assertTrue(set(r["targets"]) <= set(DWC))

    def test_the_180_second_reset_runs_in_the_sim(self):
        # 100 s between swings, two limbs in turn: each limb waits 200 s, so its damage resets before the next hit
        self.assertIsNone(ps.run("stand", "c rotator", spec(route=["head", "torso"], clock=100.0), 0)["first"])
        self.assertIsNotNone(ps.run("stand", "c rotator", spec(route=["head", "torso"], clock=1.0), 0)["first"])

    def test_epsilon_floor(self):
        st = ps.State(DWC, 7.9, 2)
        hit(st, "head", 11)
        q = ps.waterfill(ps.threat_values(st))
        d = ps.our_mixed(st)
        for l in DWC:
            self.assertAlmostEqual(d[l], (1 - ps.EPSILON) * q.get(l, 0.0) + ps.EPSILON / 3)
            self.assertGreaterEqual(d[l], ps.EPSILON / 3 - 1e-12)

    def test_his_policy_sees_our_distribution_not_our_draw(self):
        seen = []
        orig = ps.HIS["f best"]

        def spy(st, dist, rng, sp):
            t = orig(st, dist, rng, sp)
            seen.append((dict(dist), st.k))
            return t
        ps.HIS["f best"] = spy
        try:
            r = ps.run("mixed", "f best", spec(), 5)
        finally:
            ps.HIS["f best"] = orig
        for (dist, k) in seen[:10]:
            self.assertIn(r["parries"][k], dist)           # lag 0: the parry in effect was drawn from that distribution

    def test_mixed_plus_beats_stand_against_the_reacting_opponents(self):
        hiss = ["b follower", "f best", "g learned", "j look2"]
        tab = ps.table(spec(), seeds=300, ours=["stand", "mixed+"], hiss=hiss)
        for h in hiss:
            self.assertGreater(tab[("mixed+", h)]["first_mean"], tab[("stand", h)]["first_mean"], h)


class Table(unittest.TestCase):
    def test_spec_from_a_log(self):
        d = tempfile.mkdtemp(prefix="ps_log_")
        try:
            p = os.path.join(d, "2026-12-16_090000_Bob.log")
            with open(p, "w", encoding="utf-8") as f:
                f.write(HEAD + "\n".join(ROWS) + "\n# stopped: we died | 10 rows | 10.0 s\n")
            spec = ps.spec_from_log(p)
            self.assertEqual(spec["route"], ["head", "left leg", "right leg"])
            self.assertEqual(spec["d"], 7.9)
            self.assertEqual(spec["blades"], 1)
            self.assertEqual(spec["sequence"], ["head", "left leg", "right leg"])
            self.assertAlmostEqual(spec["measured_blocked"], 1 / 3, places=3)
        finally:
            shutil.rmtree(d)


class Audit20261216(unittest.TestCase):
    def test_a_run_with_no_lag_takes_the_measured_median(self):
        # OURS, the Arcturus fight: median 0.14 s; with no log the clock is DEFAULT_CLOCK (2.0 s), so 0.07 swing.
        self.assertEqual((ps.PARRY_LAG_S, ps.PARRY_LAG_P90_S), (0.14, 1.22))
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            ps.main(["--json", "--seeds", "2"])
        self.assertEqual(json.loads(buf.getvalue())["spec"]["lag"], 0.07)
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            ps.main(["--json", "--seeds", "2", "--lag", "0"])
        self.assertEqual(json.loads(buf.getvalue())["spec"]["lag"], 0.0)

    def test_the_scenarios_run_no_lag_and_the_p90_lag(self):
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            ps.main(["--json", "--seeds", "2", "--scenarios"])
        titles = list(json.loads(buf.getvalue())["scenarios"])
        self.assertIn("NO LAG", titles)
        self.assertIn("LAG p90 1.22 s (0.61 swing)", titles)

    def test_the_bard_route_is_the_head_and_an_arm(self):
        route, why = ps.ROUTES["Bard"]
        self.assertEqual(route, ["head", "left arm"])
        self.assertIn("kb/combat/fights/2026-12-16_sprucebruce_vs-bard-salisa.md", why)


class Adaptive(unittest.TestCase):
    """Policy "adaptive" is self_limb_tracking/006_Adaptive_Parry.lua."""

    def state(self, route, swings=(), parry="none", dmg=None):
        st = ps.State(route, 7.9, 2)
        st.parry = parry
        for limb, out in swings:
            st.targets.append(limb)
            st.outcomes.append(out)
        for limb, (d, last) in (dmg or {}).items():
            st.limbs.dmg[limb], st.limbs.last[limb] = d, last
        return st

    def near(self, st, want):
        got = ps.our_adaptive(st)
        self.assertEqual(set(got), set(want))
        for limb, p in want.items():
            self.assertAlmostEqual(got[limb], p, places=3)

    def test_the_numbers_are_the_shipped_ones(self):
        with open(os.path.join(ROOT, "src_new/scripts/levi_ataxia/levi/ataxia/self_limb_tracking/006_Adaptive_Parry.lua"), encoding="utf-8") as fh:
            lua = fh.read()
        m = re.search(r"local LAM, OFF_ROUTE, HOLD_AFTER, HOLD, STRENGTH, EPSILON = ([\d., ]+)", lua)
        self.assertEqual([float(x) for x in m[1].split(",")],
                         [ps.LAM, ps.OFF_ROUTE, ps.HOLD_AFTER, ps.HOLD, ps.STRENGTH, ps.EPSILON])
        for ctx, p in ps.PRIOR.items():
            m = re.search(ctx + r" = \{same = ([\d.]+), mirror = ([\d.]+), other = ([\d.]+)\}", lua)
            self.assertEqual([float(x) for x in m.groups()], [p["same"], p["mirror"], p["other"]])

    def test_the_chances_of_the_lua_test(self):
        dwc = ["head", "left leg", "right leg"]                # the same six cases as test_adaptive_parry_2026_12_18.lua
        self.near(self.state(dwc), {l: 1 / 3 for l in dwc})
        self.near(self.state(dwc, [("head", "hit"), ("head", "hit"), ("left leg", "parried"), ("head", "hit")], dmg={"head": (47.4, 7.9)}),
                  {"head": 0.5837, "left leg": 0.3605, "right leg": 0.0559})
        self.near(self.state(dwc, [("torso", "hit")] * 2, dmg={"torso": (31.6, 7.9)}),
                  {"head": 0.2037, "left leg": 0.2037, "right leg": 0.2037, "torso": 0.3889})
        self.near(self.state(dwc, [("head", "hit"), ("left leg", "parried"), ("left leg", "parried")]),
                  {"head": 0.0206, "left leg": 0.9777, "right leg": 0.0017})
        legs = ["left leg", "right leg"]
        self.near(self.state(legs, [("left leg", "hit")], "right leg", {l: (94.8, 7.9) for l in legs}), {"right leg": 1.0})
        self.near(self.state(legs, [("left leg", "hit")], "right leg", {"left leg": (94.8, 7.9), "right leg": (86.9, 7.9)}),
                  {"left leg": 0.653, "right leg": 0.347})      # one of them two hits away: a draw

    def test_it_delays_the_first_prep_more_than_the_old_rule(self):
        legs = {"route": ["head", "left leg", "right leg"], "d": 7.9, "blades": 2, "clock": 1.96}
        for shut in (0.0, 0.25):
            for his in ("b follower", "f best", "h feint"):
                new, old = (ps._fight_cell((o, his, dict(legs, shut=shut), 60))[0] for o in ("adaptive", "stand"))
                self.assertGreater(new, old * 1.1, (his, shut))

    def test_a_hammer_is_held(self):
        spec = {"route": ["head", "left leg", "right leg"], "d": 7.9, "blades": 2, "clock": 1.96}
        self.assertGreater(ps._fight_cell(("adaptive", "i hammer", spec, 60))[0], 120)

    def test_our_parry_waits_for_our_balance(self):
        # One change per return of our balance: with a 9 s slot there are far fewer sends than with the usual one.
        spec = {"route": ["head", "left leg", "right leg"], "d": 1.0, "blades": 1, "clock": 2.0}
        slow, usual = (ps.fight("adaptive", "d random", dict(spec, slot=s), 3)["sends"] for s in (9.0, 2.1))
        self.assertLess(slow, usual / 2)


if __name__ == "__main__":
    unittest.main(verbosity=1)
