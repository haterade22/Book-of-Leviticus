"""Tests for the Bard fork simulator (tools/sim/bard/bard_sim.py).

    C:/Python314/python.exe -B tools/test_bard_sim.py

1. Every parameter of tools/sim/bard/params.json has its row in tools/sim/sources.json (id bard_sim.<key>, site the
   params file, an anchor that holds the value), so the gate sim-sources hashes its source and fails on a change.
2. Hand-worked mechanics, each from its game record: the tempo counts and punctuate; the refrain first (nomos on a
   shield, then on the aura); Sunset breaks head and arm with their tonals only when both are one hit short; a back hit
   is never parried; crescendo grows on a non-ash eat and is cut by ash; FINALE needs five stacks; the Bhajan finale
   knocks focus only with a broken head; the saga is faster with more stacks, down to its floor.
3. The forks: today's dispatchOne port never kills (no RECITE); the Salisa route against Sprucebruce reaches Sunset at
   action 13, as both of her logs do; the same seed gives the same fight.
4. The victims: at least eight classes, each a row of kb/classes/threat-matrix.json.
"""
import io
import json
import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(HERE, "sim", "bard"))
import bard_sim as B  # noqa: E402

P = B.param_values()
R = B.Rules()
VICTIMS = {v["id"]: v for v in B.load_json("victims.json")["victims"]}
PLAIN = {"id": "Plain", "cures": [], "shield_start": 0.0, "p_deaf": 0.0, "p_parry": 0.0, "p_reraise": 0.0}


def duel(fork="salisa", victim=None, seed=1, **over):
    d = B.Duel(B.FORKS[fork], dict(P, **over), R, victim or PLAIN, seed)
    d.rebounding = False
    return d


class Registered(unittest.TestCase):
    def test_every_param_has_a_sources_row(self):
        with open(os.path.join(ROOT, "tools", "sim", "sources.json"), encoding="utf-8") as fh:
            ledger = json.load(fh)
        rows = {p["id"]: p for p in ledger["params"]}
        with open(os.path.join(HERE, "sim", "bard", "params.json"), encoding="utf-8") as fh:
            text = fh.read()
        for key in B.load_params():
            row = rows.get("bard_sim." + key)
            self.assertIsNotNone(row, "params.json %s has no row bard_sim.%s in tools/sim/sources.json" % (key, key))
            self.assertEqual(row["site"], "tools/sim/bard/params.json")
            self.assertIn(row["anchor"], text)
            self.assertTrue(row["anchor"].startswith('"%s": {"value": ' % key), row["anchor"])
            self.assertTrue(row.get("sources") or row.get("model"), key)
            self.assertIn("bard_sim." + key, ledger.get("stamps", {}), "never reviewed: --stamp bard_sim.%s" % key)


class Mechanics(unittest.TestCase):
    def test_moderato_is_3_2_2_and_punctuate_does_not_step(self):
        d = duel()
        seen = []
        for _ in range(7):
            seen.append(d.position())
            d.do(("blade", "flick", None, None))
        self.assertEqual(seen, ["front"] * 3 + ["side"] * 2 + ["back"] * 2)
        d.shield = True
        d.do(("blade", "punctuate", None, "nomos"))
        self.assertEqual(d.step, 7)
        self.assertFalse(d.shield)

    def test_nomos_takes_the_shield_first_then_the_aura(self):
        d = duel()
        d.shield, d.rebounding = True, True
        d.do(("blade", "highsun", "head", "nomos"))
        self.assertFalse(d.shield)
        self.assertTrue(d.rebounding)
        self.assertEqual(d.dmg["head"], 0)               # the aura rebounded the blade
        d.do(("blade", "highsun", "head", "nomos"))
        self.assertFalse(d.rebounding)
        self.assertEqual(d.dmg["head"], P["d_hit"])      # the aura went first, the blade landed

    def test_sunset_breaks_both_only_when_both_are_one_hit_short(self):
        d = duel()
        d.dmg["head"] = 100 - P["d_hit"]
        d.dmg["left arm"] = 50
        d.blade("sunset", "left", "side")
        self.assertFalse(d.broken("head"))
        d.dmg["left arm"] = 100 - P["d_hit"]
        d.blade("sunset", "left", "side")
        self.assertTrue(d.broken("head") and d.broken("left arm"))
        self.assertTrue({"impatience", "stupidity", "slickness"} <= d.affs | d.pending)

    def test_a_back_hit_is_never_parried(self):
        d = duel(p_parry=1.0)
        d.p_parry = 1.0
        d.dmg["head"] = 40
        self.assertFalse(d.hit("head", "back") is False)
        self.assertEqual(d.dmg["head"], 40 + P["d_hit"])
        self.assertFalse(d.hit("head", "front"))          # the guarded part, from the front

    def test_crescendo_grows_on_a_non_ash_eat_and_ash_sets_it_back(self):
        d = duel()
        d.cres = 2
        d.affs |= {"crescendo", "paralysis"}
        d.ev_cure("eat", "paralysis")
        self.assertEqual(d.cres, 3)
        d.ev_cure("eat", "crescendo")
        self.assertEqual(d.cres, 1)                         # stannum: 4 -> 1 in log A :590-598

    def test_finale_needs_five_and_bhajan_knocks_focus_only_on_a_broken_head(self):
        d = duel(fork="bhajan_finale")
        d.cres = 4
        self.assertFalse(d.finale())
        d.cres = 5
        self.assertTrue(d.finale())
        self.assertLess(d.focus_off_until, d.t)
        self.assertIsNone(d.song)                          # FINALE ends the performance
        d2 = duel(fork="bhajan_finale")
        d2.cres = 5
        d2.affs.add("damagedhead")
        d2.finale()
        self.assertGreater(d2.focus_off_until, d2.t)
        self.assertTrue(d2.blocked("focus"))

    def test_saga_is_faster_with_stacks_down_to_its_floor(self):
        d = duel()
        self.assertEqual(d.saga_time(1), P["saga_t1"])
        self.assertLess(d.saga_time(4), d.saga_time(2))
        self.assertEqual(d.saga_time(99), P["saga_floor"])


class Forks(unittest.TestCase):
    def test_todays_dispatch_one_never_kills(self):
        for seed in range(1, 21):
            d = B.Duel(B.FORKS["now1"], P, R, VICTIMS["Monk"], seed).run()
            self.assertIsNone(d.dead)
            self.assertFalse(d.sagas)

    def test_salisa_route_reaches_sunset_at_action_13_as_her_logs(self):
        res = B.sanity(P, R, seeds=40, out=io.StringIO())
        self.assertEqual(res["sunset_median"], 13)
        self.assertGreaterEqual(res["saga_share"], 0.5)
        self.assertTrue(14 <= res["saga_median"] <= 24, res)

    def test_fill_move_mirrors_bard_fill_move(self):
        """bard/001 bard.fillMove: only with impatience held; the back torso jab for anorexia first."""
        d = duel(fork="zz_b1")
        d.step = 5                                  # Moderato 3/2/2: index 5 is the first back slot
        d.affs |= {"asthma", "slickness"}
        self.assertIsNone(B.fill_move(d))           # no impatience: the Sunset route
        d.affs.add("impatience")
        self.assertEqual(B.fill_move(d), ("jab", "torso"))
        d.affs.add("anorexia")
        self.assertEqual(B.fill_move(d), ("highsun", "head"))

    def test_zz_b1_sunset_waits_for_its_slot(self):
        """bard.sunsetNow: from the front the Sunset waits (the other arm meanwhile); from the back it goes."""
        d = duel(fork="zz_b1")
        d.dmg["head"] = d.dmg["left arm"] = 100 - P["d_hit"]
        self.assertEqual(B.zz(d, fill=True, slot=True)[1:3], ("highsun", "right arm"))
        d.step = 5
        self.assertEqual(B.zz(d, fill=True, slot=True)[1:3], ("sunset", "left"))
        self.assertEqual(B.zz(d)[1], "sunset")   # v4.7.716 (slot=False) never waits
        # bard.sunsetWaitMove: the other arm already prepped is not hit (it would break outside a Sunset).
        d = duel(fork="zz_b1")
        d.dmg["head"] = d.dmg["left arm"] = d.dmg["right arm"] = 100 - P["d_hit"]
        self.assertEqual(B.zz(d, fill=True, slot=True)[1:3], ("jab", "torso"))

    def test_zz_b2_strips_a_deaf_target_before_the_recital(self):
        """bard.deafStripRound: on a truelock a deaf target gets the prosodion jab first; under rebounding the chain."""
        d = duel(fork="zz_b2")
        d.affs |= set(B.TRUELOCK)
        d.deaf = True
        self.assertEqual(B.FORKS["zz_b2"]["policy"](d), ("blade", "jab", "torso", "prosodion"))
        d.rebounding = True
        self.assertNotEqual(B.FORKS["zz_b2"]["policy"](d)[0], "recite")
        d.rebounding, d.deaf = False, False
        self.assertEqual(B.FORKS["zz_b2"]["policy"](d), ("recite",))

    def test_zz_b2_has_no_fang_and_even_preps(self):
        """The fang jab is gone; the left arm is prepped while its damage is not above the head's."""
        d = duel(fork="zz_b2")
        d.cres = 1
        d.sunset_t = d.t
        self.assertNotEqual(B.FORKS["zz_b2"]["policy"](d)[0], "fang")
        d = duel(fork="zz_b2")
        d.cres, d.dmg["head"] = 1, 22
        self.assertEqual(B.FORKS["zz_b2"]["policy"](d)[1:3], ("highsun", "left arm"))

    def test_same_seed_same_fight(self):
        a = B.Duel(B.FORKS["adaptive"], P, R, VICTIMS["Magi"], 7).run()
        b = B.Duel(B.FORKS["adaptive"], P, R, VICTIMS["Magi"], 7).run()
        self.assertEqual((a.dead, a.t, a.log), (b.dead, b.t, b.log))


class LuaInStep(unittest.TestCase):
    """The simulator's numbers and orders are the shipped Lua's (bard/001), so neither can drift alone (the tier-1
    review of 3c96cba22, tests F1)."""
    LUA = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "levi_scripts", "bard", "001_LeviBard.lua")

    def lua(self):
        with open(self.LUA, encoding="utf-8") as fh:
            return fh.read()

    def const(self, name):
        import re
        m = re.search(r"^bard\.%s\s*=\s*([0-9.]+)" % name, self.lua(), re.M)
        self.assertIsNotNone(m, "bard.%s not found in bard/001" % name)
        return float(m.group(1))

    def test_constants(self):
        self.assertEqual(self.const("SUNSET_WAIT_SECS"), float(P["sunset_wait"]))
        self.assertEqual(self.const("FLICK_GAP_SECS"), B.FLICK_GAP)
        self.assertEqual(self.const("DEAF_STRIP_SECS"), B.DEAF_STRIP_SECS)
        self.assertEqual(self.const("STALL_SECS"), B.STALL_SECS)

    def test_solo_lock_order_is_the_default_cure_order(self):
        """bard.SOLO_LOCK_ORDER (wave B3) is what model_order gives a victim of the default curing: the lock piece he
        cures latest first (asthma 7 before paralysis 3 and slickness 3, kb/sim/rules.json)."""
        import re
        m = re.search(r"^bard\.SOLO_LOCK_ORDER\s*=\s*\{([^}]*)\}", self.lua(), re.M)
        lua = tuple(re.findall(r'"(\w+)"', m.group(1)))
        sim = tuple(B.REFRAIN_AFF[x] for x in B.model_order(duel(fork="zz_b3"))[:3])
        self.assertEqual(lua, sim)

    def test_block_moves(self):
        import re
        block = self.lua().split("bard.BLOCK_MOVES = {", 1)[1].split("\n}", 1)[0]
        lua = {k: tuple(re.findall(r'\{ "(\w+)", "([\w ]+)" \}', v))
               for k, v in re.findall(r"(\w+) = \{((?:\s*\{[^}]*\},?)+)\s*\}", block)}
        self.assertEqual(lua, B.BLOCK_MOVES)

    def test_fill_moves_order(self):
        import re
        block = self.lua().split("bard.FILL_MOVES = {", 1)[1].split("\n}", 1)[0]
        rows = re.findall(r'aff = "(\w+)",\s*move = "(\w+)",\s*limb = "([\w ]+)"', block)
        self.assertEqual(tuple(rows), B.FILL_MOVES)


class WaveB3(unittest.TestCase):
    """Wave B3 (2026-12-18): the victim's own cure order (--vprio), the order fork, the stall blocker, pre-restoration."""

    def test_vprio_changes_the_victim_and_model_order_follows_it(self):
        d = duel(fork="zz_b3")
        self.assertEqual(B.model_order(d)[:3], ("ode", "paean", "ghazal"))
        v = dict(PLAIN, prio={"paralysis": 9, "asthma": 1})
        d = duel(fork="zz_b3", victim=v)
        self.assertEqual(d.prio("paralysis"), 9)
        self.assertEqual(B.model_order(d)[:3], ("paean", "ghazal", "ode"))

    def test_stall_blocker_needs_a_seen_cure_and_a_stall(self):
        v = dict(PLAIN, cures=[{"name": "fitness", "kind": "asthma", "blocked_by": ["weariness"],
                                "lockout": "lockout_fitness"}])
        d = duel(fork="zz_b3", victim=v)
        d.affs |= {"impatience", "asthma", "slickness"}
        d.sunset_t, d.step = 0.0, 3                       # moderato 3/2/2: step 3 is the first side slot
        d.t = B.STALL_SECS - 1
        self.assertIsNone(B.stall_block(d))               # not stalled yet
        d.t = B.STALL_SECS
        self.assertIsNone(B.stall_block(d))               # stalled, but fitness never seen
        d.mem["class_used"] = {"fitness": 1}
        self.assertEqual(B.stall_block(d)[1:3], ("highsun", "left arm"))
        d.dmg["left arm"] = 100 - P["d_hit"]              # prepped: never broken outside a Sunset
        self.assertEqual(B.stall_block(d)[1:3], ("highsun", "right arm"))

    def test_pre_restoration_mends_the_head_only_if_it_broke(self):
        v = dict(PLAIN, prerestore=["head"])
        d = duel(victim=v)
        for p in ("head", "left arm"):
            d.dmg[p] = 100 - P["d_hit"]
        self.assertTrue(d.pre_restore())
        self.assertFalse(d.pre_restore())                 # the salve is busy
        d.break_part("head")
        d.ev_prerest(("head",))
        self.assertFalse(d.broken("head"))
        self.assertEqual(d.mem["prerest"], [1, 1])


class Victims(unittest.TestCase):
    def test_eight_or_more_classes_each_a_threat_matrix_row(self):
        with open(os.path.join(ROOT, "kb", "classes", "threat-matrix.json"), encoding="utf-8") as fh:
            rows = json.load(fh)["rows"]
        real = [v for v in VICTIMS.values() if not v.get("sanity")]
        self.assertGreaterEqual(len(real), 8)
        for v in VICTIMS.values():
            self.assertIn(v["row"], rows, v["id"])
            for c in v["cures"]:
                self.assertIn(c.get("lockout") or c.get("period"), P, (v["id"], c["name"]))


if __name__ == "__main__":
    unittest.main(verbosity=1)
