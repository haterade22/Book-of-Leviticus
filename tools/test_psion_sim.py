"""Tests for the Psion solo duel simulator (tools/sim/psion/psion_sim.py).

    C:/Python314/python.exe -B tools/test_psion_sim.py

1. Every parameter of tools/sim/psion/params.json has its row in tools/sim/sources.json (id psion_sim.<key>, site the
   params file, an anchor that holds the value, kb sources or a model reason, and a stamp), so the gate sim-sources
   hashes its source and fails on a change.
2. The REAL 001 picks: the round of this tree never sends PSI TRANSCEND below full transcendence (wave B3: record
   psionics_transcend_2723, "[skill to use if full transcendence only]"), so a model where that costs equilibrium
   (transcend_low_eq 3) changes nothing for it; the same seed gives the same fight; a Serpent victim dies by DECONSTRUCT.
3. The unweaving model: a spirit smoke takes one level (weaving_unweave_2370), a mind or body eat takes the unweaving.
Exit 2 (NOT RUN) when lupa is missing.
"""
import json
import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(HERE, "sim", "psion"))
import psion_sim as S  # noqa: E402

if S.lupa is None:
    print("NOT RUN: test_psion_sim needs lupa with Lua 5.1 (use C:/Python314/python)", file=sys.stderr)
    sys.exit(2)

P = S.params()
R = S.AP.Rules()
VICTIMS = {v["id"]: v for v in S.victims()}
_PICKER = []


def picker():
    if not _PICKER:
        _PICKER.append(S.Picker())
    return _PICKER[0]


def duel(victim="Serpent", seed=1, **over):
    return S.Duel(picker(), dict(P, **over), R, VICTIMS[victim], seed)


def quiet(d):
    """No class cure fires (they would take a fresh affliction at once): for the unit cases below."""
    d.cure_ready = {i: 1e9 for i in range(len(d.V["cures"]))}
    return d


class Registered(unittest.TestCase):
    def test_every_param_has_a_sources_row(self):
        with open(os.path.join(ROOT, "tools", "sim", "sources.json"), encoding="utf-8") as fh:
            ledger = json.load(fh)
        rows = {p["id"]: p for p in ledger["params"]}
        with open(os.path.join(HERE, "sim", "psion", "params.json"), encoding="utf-8") as fh:
            text = fh.read()
        for key, meta in json.loads(text).items():
            if key.startswith("_"):
                continue
            row = rows.get("psion_sim." + key)
            self.assertIsNotNone(row, "params.json %s has no row psion_sim.%s in tools/sim/sources.json" % (key, key))
            self.assertEqual(row["site"], "tools/sim/psion/params.json")
            self.assertIn(row["anchor"], text)
            self.assertTrue(row.get("sources") or row.get("model"), key)
            self.assertIn(meta["tag"], ("BASE", "OURS", "ANOTHER PLAYER", "MODEL"), key)
            self.assertIn("psion_sim." + key, ledger.get("stamps", {}), "never reviewed: --stamp psion_sim.%s" % key)


class RealPicks(unittest.TestCase):
    def test_no_transcend_below_full(self):
        d = duel(seed=3, transcend_low_eq=3.0).run()
        self.assertEqual(d.count.get("transcend below full", 0), 0, d.count)

    def test_the_old_round_sent_it_every_round(self):
        # The file of v4.7.725 (before wave B3) is not in the tree; the harness's chain parser is checked instead.
        d = quiet(duel(seed=3))
        d.trans = 40
        d.run_chain("psi transcend shatter Victim::weave sever Victim")
        self.assertEqual(d.count.get("transcend below full"), 1)
        self.assertIn("clumsiness", d.affs | {a for a in d.pending})

    def test_same_seed_same_fight(self):
        a = duel(seed=7).run()
        b = duel(seed=7).run()
        self.assertEqual((a.dead, round(a.t, 3), a.count), (b.dead, round(b.t, 3), b.count))

    def test_a_serpent_dies_by_deconstruct(self):
        kills = [duel(seed=s).run().dead for s in range(1, 6)]
        self.assertIn("deconstruct", kills, kills)


class Unweaving(unittest.TestCase):
    def test_spirit_smoke_takes_one_level(self):
        d = quiet(duel())
        d.give("unweavingspirit")
        d.uw["spirit"] = 3
        d.affs.add("criticalspirit")
        d.take("unweavingspirit")
        self.assertEqual(d.uw["spirit"], 2)
        self.assertIn("unweavingspirit", d.affs)
        self.assertNotIn("criticalspirit", d.affs)

    def test_mind_eat_takes_the_unweaving(self):
        d = quiet(duel())
        d.give("unweavingmind")
        d.uw["mind"] = 3
        d.affs.add("criticalmind")
        d.take("unweavingmind")
        self.assertEqual(d.uw["mind"], 0)
        self.assertNotIn("criticalmind", d.affs)


if __name__ == "__main__":
    unittest.main(verbosity=1)
