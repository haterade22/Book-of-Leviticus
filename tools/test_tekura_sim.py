#!/usr/bin/env python3
"""tools/sim/tekura/tekura_sim.py: a 2-seed smoke run exits 0 with its MODEL table, the simulator runs the SHIPPED
tekura/002 of the tree (and `shipped` the one of HEAD), the victim's limb rules (a hit cannot pass 100 from below, the cap
200, a restoration resolves on the broken limb of its area), the kills (four backbreakers, three on bruised ribs, prone at
each), and every parameter of params.json is registered in tools/sim/sources.json.

    python -B tools/test_tekura_sim.py
"""
import contextlib
import io
import json
import os
import sys
import unittest

sys.dont_write_bytecode = True
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools", "sim", "tekura"))
os.chdir(ROOT)

try:
    import lupa.lua51  # noqa: F401
except ImportError:  # pragma: no cover
    print("NOT RUN: tools/test_tekura_sim.py needs lupa with Lua 5.1", file=sys.stderr)
    sys.exit(2)

import tekura_sim  # noqa: E402

# Named here, not taken from tekura_sim (a test that reads the path through the module under test passes when the sim
# loads another file).
SHIPPED = "src_new/scripts/levi_ataxia/levi/levi_scripts/tekura/002_Tekura_6Limb_Offense.lua"


def run(argv):
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        code = tekura_sim.main(argv)
    return code, out.getvalue()


class Smoke(unittest.TestCase):
    def test_two_seed_run(self):
        code, text = run(["--seeds", "2", "--fork", "auto", "--fork", "wrench", "--victim", "ssc", "--victim", "legs"])
        self.assertEqual(code, 0)
        self.assertIn("MODEL (UNCHECKED)", text.splitlines()[0])
        self.assertTrue(any(l.startswith("ssc") for l in text.splitlines()), text)

    def test_the_tree_fork_runs_the_tree_file(self):
        self.assertEqual(tekura_sim.FORKS["auto"][0], SHIPPED)
        self.assertEqual(tekura_sim.FORKS["shipped"][0], "HEAD")


class Victim(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.picker = tekura_sim.Picker(SHIPPED, [])
        cls.P = tekura_sim.params()

    def duel(self, victim="ssc"):
        return tekura_sim.Duel(self.picker, self.P, victim, 1)

    def test_a_hit_does_not_pass_100_from_below_and_the_cap_is_200(self):
        d = self.duel()
        d.hits["head"] = 90
        d.add_hit("head", 19)
        self.assertEqual(d.hits["head"], 100)
        d.add_hit("head", 150)
        self.assertEqual(d.hits["head"], 200)

    def test_a_restoration_heals_the_broken_limb_of_its_area_and_leaves_a_mending(self):
        d = self.duel()
        d.hits["left leg"] = 100
        d.pending = (0.0, "legs")
        d.victim_step()
        self.assertEqual(d.hits["left leg"], 0)
        self.assertTrue(d.mend["left leg"])
        self.assertFalse(d.legs_sound())

    def test_a_mangled_limb_goes_down_one_level_by_a_restoration(self):
        # review 2026-12-17: tekura_sim.py healed a mangled limb completely in one restoration
        d = self.duel()
        d.hits["head"] = 200
        d.pending = (0.0, "head")
        d.victim_step()
        self.assertEqual(d.hits["head"], 100)
        d.pending = (0.0, "head")
        d.victim_step()
        self.assertEqual(d.hits["head"], 0)

    def test_four_backbreakers_kill_three_on_ribs_and_each_needs_prone(self):
        d = self.duel()
        d.prone = True
        for i in range(3):
            d.t = 4.0 * i
            d.act("bbt Victim")
        self.assertIsNone(d.dead)
        d.t = 12.0
        d.act("bbt Victim")
        self.assertEqual(d.by, "bbt")
        d = self.duel()
        d.prone, d.ribs_until = True, 99.0
        for i in range(3):
            d.t = 4.0 * i
            d.act("bbt Victim")
        self.assertEqual(d.by, "bbt")
        d = self.duel()
        d.act("bbt Victim")
        self.assertEqual(d.bbt_n, 0)

    def test_the_wrench_needs_the_horse_stance(self):
        # review 2026-12-17: "A wrench beside two punches needs the Horse stance" (record 840); the sim had no check
        d = self.duel()
        d.hits.update({"torso": 100, "left arm": 100, "right arm": 100})
        d.stance = "Bear"
        d.act("combo Victim wrt torso hfp left hfp right")
        self.assertFalse(d.prone)
        self.assertLessEqual(d.ribs_until, d.t)

    def test_the_torso_wrench_prones_only_with_both_arms_broken(self):
        d = self.duel()
        d.stance = "Horse"
        d.hits.update({"torso": 100, "left arm": 100})
        d.act("combo Victim wrt torso hfp left hfp right")
        self.assertFalse(d.prone)
        self.assertGreater(d.ribs_until, d.t)
        d = self.duel()
        d.stance = "Horse"
        d.hits.update({"torso": 100, "left arm": 100, "right arm": 100})
        d.act("combo Victim wrt torso hfp left hfp right")
        self.assertTrue(d.prone)


class Registered(unittest.TestCase):
    def test_every_parameter_is_registered(self):
        with open(os.path.join(ROOT, "tools", "sim", "tekura", "params.json"), encoding="utf-8") as fh:
            keys = [k for k in json.load(fh) if not k.startswith("_")]
        with open(os.path.join(ROOT, "tools", "sim", "sources.json"), encoding="utf-8") as fh:
            ids = {p["id"] for p in json.load(fh)["params"]}
        missing = [k for k in keys if "tekura_sim." + k not in ids]
        self.assertEqual(missing, [])


if __name__ == "__main__":
    unittest.main(verbosity=1)
