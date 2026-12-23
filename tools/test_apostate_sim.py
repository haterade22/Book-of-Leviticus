"""Tests for the Apostate fork simulator (tools/sim/apostate/apostate_sim.py).

    C:/Python314/python.exe -B tools/test_apostate_sim.py

1. Every parameter of tools/sim/apostate/params.json has its row in tools/sim/sources.json (id apostate_sim.<key>, site
   the params file, an anchor that holds the value), and a stamp, so the gate sim-sources fails on a changed source.
2. Hand-worked mechanics, each from its record or our log: DEADEYES spends 2.0 s of balance and waits for equilibrium
   (a DISFIGURE rider delays the next round to 2.55 s); SICKEN gives manaleech, then slickness; two sleeps strip
   insomnia and sleep; without hypersomnia he wakes at once, with it he sleeps on; voyria kills when it stays; a passive
   cure takes voyria first; our attack drops our rebounding; today's fork sends 'haemophilia' to a Magi and is refused.
3. GROUP: allies' venoms land on the target; the group round never sends a non-evileye (today's sr does, to a Magi).
   The 120 s stress test with no landing lines of ours: no zero-time loop, no stall, the adaptive fork never locks onto
   one pair. The same seed gives the same fight.
4. The victims: at least eight classes, each a row of kb/classes/threat-matrix.json. The Runewarden row, calibrated,
   gives today's fork a round clock near the Arcturus log's 3.25 s.
5. Phase 3: DEMON CORRUPT kills at corrupt_affs and else lifts only our evileye curses (record 224); the shipped port
   (weariness first against FITNESS, the kelp stack otherwise, manaleech behind a shielded asthma); the asthma check
   (DISFIGURE on the manaleech round, a smoke in his smoke clock = cured, none = stuck); the LOCK/MENTAL loop.
"""
import io
import json
import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(HERE, "sim", "apostate"))
import apostate_sim as A  # noqa: E402

P = A.param_values()
R = A.Rules()
VICTIMS = {v["id"]: v for v in A.victims()}
PLAIN = {"id": "Plain", "row": "Apostate", "cures": []}


def quiet(**over):
    q = dict(P, disrupt_rate=0.0, curseward_rate=0.0, p_fail1=0.0, nightmare=0)
    q.update(over)
    return q


def duel(policy, victim=None, seed=1, **over):
    return A.Duel({"policy": policy}, quiet(**over), R, victim or PLAIN, seed)


def script(*acts):
    """A policy that plays the given actions, then waits with a harmless round."""
    seq = list(acts)

    def pol(d):
        return seq.pop(0) if seq else ("deadeyes", "stupid", "dizzy")
    return pol


class Registered(unittest.TestCase):
    def test_every_param_has_a_sources_row(self):
        with open(os.path.join(ROOT, "tools", "sim", "sources.json"), encoding="utf-8") as fh:
            ledger = json.load(fh)
        rows = {p["id"]: p for p in ledger["params"]}
        with open(os.path.join(HERE, "sim", "apostate", "params.json"), encoding="utf-8") as fh:
            text = fh.read()
        for key in A.load_params():
            row = rows.get("apostate_sim." + key)
            self.assertIsNotNone(row, "params.json %s has no row apostate_sim.%s in tools/sim/sources.json" % (key, key))
            self.assertEqual(row["site"], "tools/sim/apostate/params.json")
            self.assertIn(row["anchor"], text)
            self.assertTrue(row["anchor"].startswith('"%s": {"value": ' % key), row["anchor"])
            self.assertTrue(row.get("sources") or row.get("model"), key)
            self.assertIn("apostate_sim." + key, ledger.get("stamps", {}), "never reviewed: --stamp apostate_sim.%s" % key)


class Mechanics(unittest.TestCase):
    def test_deadeyes_two_seconds_and_an_eq_rider_delays_the_next(self):
        d = duel(script(("deadeyes", "stupid", "dizzy"), ("deadeyes", "stupid", "dizzy", "disfigure"),
                        ("deadeyes", "stupid", "dizzy")), fight_cap=7.0)
        d.run()
        ts = [round(t, 2) for t, _ in d.sends[:3]]
        self.assertEqual(ts[0], 0.0)
        self.assertAlmostEqual(ts[1], 2.0 + P["round_gap"], places=2)           # balance 2.0 (OURS)
        self.assertAlmostEqual(ts[2] - ts[1], 3.0 * 0.85 + P["round_gap"], places=2)   # DISFIGURE 2.55 > 2.0

    def test_sicken_gives_manaleech_then_slickness(self):
        d = duel(script(("deadeyes", "asthma", "sicken")), fight_cap=0.01)
        d.run()
        self.assertIn("manaleech", d.affs)
        self.assertNotIn("slickness", d.affs)
        d.curse("sicken")
        self.assertIn("slickness", d.affs)

    def test_two_sleeps_strip_insomnia_and_sleep_and_he_wakes_without_hypersomnia(self):
        d = duel(script(), fight_cap=0.01, p_insomnia=1.0)
        d.run()
        self.assertTrue(d.insomnia)
        d.curse("sleep")
        self.assertFalse(d.insomnia)
        d.curse("sleep")
        self.assertTrue(d.asleep())
        self.assertAlmostEqual(d.asleep_until - d.t, P["wake_nohyp"])            # ours: 0.04-0.13 s

    def test_a_hypersomniac_sleeps_on(self):
        d = duel(script(), fight_cap=5.0, p_insomnia=0.0, hyp_holds_sleep=1)
        d.affs.add("hypersomnia")
        d.affs.add("anorexia")                                                    # he cannot eat the ash
        d.curse("sleep")
        d.run()
        self.assertTrue(d.asleep(), "a hypersomniac with hyp_holds_sleep stays asleep")
        d2 = duel(script(), fight_cap=5.0, p_insomnia=0.0, hyp_holds_sleep=0)
        d2.affs.add("hypersomnia")
        d2.affs.add("anorexia")
        d2.curse("sleep")
        d2.run()
        self.assertFalse(d2.asleep())

    def test_voyria_kills_when_it_stays_and_a_passive_cure_takes_it_first(self):
        d = duel(script(("deadeyes", "anorexia", "plague")), fight_cap=P["voyria_kill_s"] + 1.0)
        d.affs.update({"slickness", "impatience", "paralysis", "asthma"})        # the truelock: no cure for it
        d.run()
        self.assertEqual(d.dead, "voyria")
        v = {"id": "Pass", "row": "Apostate", "cures": [{"name": "syphon", "kind": "one", "passive": True,
                                                         "passive_first": True, "period": "passive_period"}]}
        d2 = A.Duel({"policy": script(("deadeyes", "stupid", "plague"))}, quiet(fight_cap=0.01), R, v, 1)
        d2.run()
        self.assertIn("voyria", d2.affs)
        d2.ev_passive(0)
        self.assertNotIn("voyria", d2.affs)
        self.assertIn("stupidity", d2.affs)

    def test_our_attack_drops_rebounding(self):
        d = duel(script(), fight_cap=0.01, disrupt_rate=0.01)
        d.run()
        d.t, d.last_attack = 20.0, 19.0                                           # attacked 1 s ago: no aura
        d.ev_disrupt()
        self.assertEqual(d.disrupts, [1, 0])
        d.t, d.last_attack, d.para_until = 40.0, 20.0, 0.0                       # 20 s idle: the aura is up
        d.ev_disrupt()
        self.assertEqual(d.disrupts, [1, 1])

    def test_today_sends_haemophilia_to_a_magi_and_is_refused(self):
        d = A.Duel(A.FORKS["now"], quiet(fight_cap=120.0), R, VICTIMS["Magi"], 3)
        d.run()
        self.assertGreater(d.refused, 0)
        d2 = A.Duel(A.FORKS["adaptive"], quiet(fight_cap=120.0), R, VICTIMS["Magi"], 3)
        d2.run()
        self.assertEqual(d2.refused, 0)


class Forks(unittest.TestCase):
    def test_stress_no_loop_no_stall(self):
        out = io.StringIO()
        self.assertEqual(A.stress(P, R, out=out), [], out.getvalue()[-2000:])

    def test_same_seed_same_fight(self):
        v = VICTIMS["Runewarden"]
        a = A.Duel(A.FORKS["adaptive"], P, R, v, 42).run()
        b = A.Duel(A.FORKS["adaptive"], P, R, v, 42).run()
        self.assertEqual([x for _, x in a.sends], [x for _, x in b.sends])
        self.assertEqual((a.dead, round(a.t, 6)), (b.dead, round(b.t, 6)))

    def test_the_adaptive_fork_learns_that_sleep_does_not_hold(self):
        v = VICTIMS["Monk"]
        d = A.Duel(A.FORKS["adaptive"], dict(P, hyp_holds_sleep=0, disrupt_rate=0.0), R, v, 5).run()
        sleeps = [t for t, a in d.sends if a[:3] == ("deadeyes", "sleep", "sleep")]
        self.assertLessEqual(len(sleeps), 2, "it tried sleep %d times after it saw him wake at once" % len(sleeps))
        self.assertIs(d.mem.get("sleep_ok"), False)


class Group(unittest.TestCase):
    def test_allies_land_venoms_and_the_group_round_never_sends_haemophilia(self):
        PP = dict(P, group_rate=1.0, nightmare=0)
        d = A.Duel(A.FORKS["group"], PP, R, VICTIMS["Magi"], 4).run()
        self.assertEqual(d.refused, 0)
        self.assertIsNotNone(d.dead)
        d2 = A.Duel(A.FORKS["group_now"], PP, R, VICTIMS["Magi"], 4).run()
        self.assertGreater(d2.refused, 0)                                         # today's sr: 'haemophilia'

    def test_group_damage_kills_a_held_truelock_only(self):
        d = duel(script(), fight_cap=30.0, group_rate=0.5, group_kill_s=8.0)
        d.affs.update(A.TRUELOCK)
        d.affs.add("weariness")
        d.lock_since = None
        d.run()
        # The plain victim cannot cure a held truelock, so the group's damage kills it group_kill_s after the lock.
        self.assertEqual(d.dead, "group damage")
        self.assertGreaterEqual(d.t, 8.0)
        self.assertLess(d.t, 9.0)
        # No group: the same lock dies to voyria or nothing, never to group damage.
        d2 = duel(script(), fight_cap=30.0, group_rate=0.0, group_kill_s=8.0)
        d2.affs.update(A.TRUELOCK)
        d2.run()
        self.assertNotEqual(d2.dead, "group damage")


class Victims(unittest.TestCase):
    def test_eight_or_more_classes_each_a_threat_matrix_row(self):
        with open(os.path.join(ROOT, "kb", "classes", "threat-matrix.json"), encoding="utf-8") as fh:
            rows = json.load(fh)["rows"]
        self.assertGreaterEqual(len({v["row"] for v in VICTIMS.values()}), 8)
        for v in VICTIMS.values():
            self.assertIn(v["row"], rows, v["id"])
            for c in v["cures"]:
                self.assertIn(c.get("lockout") or c.get("period"), P, (v["id"], c["name"]))

    def test_runewarden_row_is_calibrated_to_the_arcturus_round_clock(self):
        res = A.calibrate(P, R, seeds=12, out=io.StringIO())
        self.assertLess(abs(res["round_s"] - A.ARCTURUS["round_s"]) / A.ARCTURUS["round_s"], 0.3, res)


class Phase3(unittest.TestCase):
    """Phase 3 (2026-12-18): DEMON CORRUPT, the shipped lock order ported, the asthma check and the LOCK/MENTAL loop."""

    def test_corrupt_kills_at_corrupt_affs_else_lifts_only_our_curses(self):
        d = duel(script(), corrupt_affs=3)
        d.curse("asthma")
        d.curse("paralysis")
        d.give("prone")
        d.do(("corrupt",))
        self.assertIsNone(d.dead)
        self.assertEqual(d.affs, {"prone"})                  # our two curses lifted (record 224), the rest stays
        self.assertAlmostEqual(d.eq_at, 3.0 * P["eq_factor"])
        d2 = duel(script(), corrupt_affs=2)
        d2.curse("asthma")
        d2.curse("paralysis")
        d2.do(("corrupt",))
        self.assertEqual(d2.dead, "corrupt")

    def test_shipped_port_weariness_first_against_fitness_and_kelp_stack_otherwise(self):
        d = duel(A.p_shipped, VICTIMS["Runewarden"])
        self.assertEqual(A.ship_primary(d), "weariness")
        d = duel(A.p_shipped)
        self.assertEqual(A.ship_primary(d), "clumsy")
        d.B.landed("asthma")
        self.assertEqual(A.ship_primary(d), "manaleech")     # paralysis lands with it and he cures it first (SSC 3 < 7)

    def test_the_asthma_check_rides_disfigure_on_the_manaleech_round_and_reads_his_smoke(self):
        for smoked, want in ((True, "cured"), (False, "stuck")):
            d = duel(A.p_fork)
            d.B.landed("asthma")
            act = A.p_fork(d)
            self.assertIn("manaleech", act[1:3])
            self.assertEqual(act[-1], "disfigure")
            end = d.mem["probe"]["end"]
            self.assertAlmostEqual(end, R.clocks["smoke"][1] + 0.5)
            d.t = end + 0.01
            if smoked:
                d.B.last["smoke"] = end - 0.5
            self.assertEqual(A.probe_result(d), want)
            self.assertEqual(d.mem.get("losses", 0), 1 if smoked else 0)

    def test_two_cured_asthmas_fork_to_mental_and_his_goldenseal_eat_brings_it_back(self):
        d = duel(A.p_fork)
        self.assertEqual(A.route(d), "lock")
        d.mem["losses"] = P["fork_losses"]
        d.t = 10.0
        self.assertEqual(A.route(d), "mental")
        self.assertEqual(A.p_fork(d)[1], "impatience")      # the mental flood: impatience, stupidity, dizziness, vertigo
        d.t = 11.0
        d.B.last_herb["goldenseal"] = 10.5                   # within one round of the fork: not yet
        self.assertEqual(A.route(d), "mental")
        d.B.last_herb["goldenseal"] = 12.5
        d.t = 13.0
        self.assertEqual(A.route(d), "lock")


class Finish(unittest.TestCase):
    """The finish (2026-12-18). Break-backs: named at each case."""
    LOCK = ("paralysis", "asthma", "anorexia", "slickness", "impatience")

    def locked(self, policy=None, **over):
        d = duel(policy or A.FORKS["fin_block"]["policy"], **over)
        for a in self.LOCK:
            d.give(a)
            d.B.landed(a)
            d.B.set(a, 1.0)
        return d

    def test_four_shrivels_then_vivisect(self):
        # break-back: take 2 limbs a SHRIVEL, or leave eq_shrivel out of the action's time
        d = self.locked()
        t0 = d.t
        for n in range(1, 5):
            d.t = d.do(("shrivel",))
            self.assertEqual(d.broken, n)
        self.assertGreaterEqual(d.t - t0, 4 * d.eq(P["eq_shrivel"]))
        d.do(("vivisect",))
        self.assertEqual(d.dead, "vivisect")

    def test_vivisect_with_three_limbs_kills_nobody(self):
        d = self.locked()
        for _ in range(3):
            d.do(("shrivel",))
        d.do(("vivisect",))
        self.assertIsNone(d.dead)

    def test_restore_heals_the_limbs_only_when_he_is_not_paralysed(self):
        # break-back: drop the paralysis condition of Duel.restore
        d = self.locked()
        d.do(("shrivel",))
        d.do(("shrivel",))
        d.restore()
        self.assertEqual(d.broken, 2)
        d.take("paralysis")
        d.restore()
        self.assertEqual(d.broken, 0)

    def test_the_chooser_takes_the_shortest_and_no_trample_in_a_group(self):
        # break-back: max for min in p_fin's "fast"
        d = self.locked()
        t = A.fin_times(d, False)
        self.assertEqual(A.p_fin(d, "fast")[0], min(sorted(t), key=lambda k: t[k]))
        self.assertNotIn("trample", A.fin_times(d, True))

    def test_the_doubtful_piece_again_with_paralysis_second(self):
        # break-back: sort the doubtful pieces the other way round
        d = self.locked()
        d.B.set("anorexia", 0.6)
        d.B.set("impatience", 0.4)
        d.B.set("paralysis", 0.5)
        self.assertEqual(A.sure_pair(d), ("deadeyes", "impatience", "paralysis"))
        d.B.set("impatience", 0.1)
        self.assertIsNone(A.sure_pair(d))


if __name__ == "__main__":
    unittest.main(verbosity=1)
