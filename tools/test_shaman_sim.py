"""Tests for the Shaman solo duel simulator (tools/sim/shaman/shaman_sim.py).

    C:/Python314/python.exe -B tools/test_shaman_sim.py

1. Every parameter of tools/sim/shaman/params.json has its row in tools/sim/sources.json (id shaman_sim.<key>, site the
   params file, an anchor that holds the value, kb sources or a model reason, and a stamp), so the gate sim-sources
   hashes its source and fails on a change.
2. The swiftcurse charge (the wave B2 review, Zax's log kb/raw/logs/2026-11-14_zax_shaman-vs-nikolais_breach-soulrend_mtfwoA4F.txt
   :188, :222, :308): only SWIFTCURSE <target> <curse> spends a charge and is fast; a plain CURSE leaves the count and
   costs 2.20 s; swift_all_curses is 0 and tagged ANOTHER PLAYER.
3. The REAL 028 picks: a smoke run of the shipped tzantza mode kills a Monk, the shipped lock mode reaches a kill only by
   the seal (curse anorexia + coagulation slickness), and the same seed gives the same fight.
Exit 2 (NOT RUN) when lupa is missing.
"""
import json
import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(HERE, "sim", "shaman"))
import shaman_sim as S  # noqa: E402

if S.lupa is None:
    print("NOT RUN: test_shaman_sim needs lupa with Lua 5.1 (use C:/Python314/python)", file=sys.stderr)
    sys.exit(2)

P = S.params()
R = S.AP.Rules()
VICTIMS = {v["id"]: v for v in S.victims()}
_PICKERS = {}


def picker(spec):
    if spec not in _PICKERS:
        _PICKERS[spec] = S.Picker(spec)
    return _PICKERS[spec]


def duel(spec, victim="Monk", seed=1, **over):
    return S.Duel(picker(spec), dict(P, **over), R, VICTIMS[victim], seed)


class Registered(unittest.TestCase):
    def test_every_param_has_a_sources_row(self):
        with open(os.path.join(ROOT, "tools", "sim", "sources.json"), encoding="utf-8") as fh:
            ledger = json.load(fh)
        rows = {p["id"]: p for p in ledger["params"]}
        with open(os.path.join(HERE, "sim", "shaman", "params.json"), encoding="utf-8") as fh:
            text = fh.read()
        for key, meta in json.loads(text).items():
            if key.startswith("_"):
                continue
            row = rows.get("shaman_sim." + key)
            self.assertIsNotNone(row, "params.json %s has no row shaman_sim.%s in tools/sim/sources.json" % (key, key))
            self.assertEqual(row["site"], "tools/sim/shaman/params.json")
            self.assertIn(row["anchor"], text)
            self.assertTrue(row["anchor"].startswith('"%s": {"value": ' % key), row["anchor"])
            self.assertTrue(row.get("sources") or row.get("model"), key)
            self.assertIn(meta["tag"], ("BASE", "OURS", "ANOTHER PLAYER", "MODEL"), key)
            self.assertIn("shaman_sim." + key, ledger.get("stamps", {}), "never reviewed: --stamp shaman_sim.%s" % key)


class Charge(unittest.TestCase):
    def test_swift_all_curses_is_zero_from_zax_log(self):
        with open(os.path.join(HERE, "sim", "shaman", "params.json"), encoding="utf-8") as fh:
            meta = json.load(fh)["swift_all_curses"]
        self.assertEqual(meta["value"], 0)
        self.assertEqual(meta["tag"], "ANOTHER PLAYER")
        self.assertIn("2026-11-14_zax_shaman-vs-nikolais_breach-soulrend_mtfwoA4F.txt", meta["source"])
        with open(os.path.join(ROOT, "kb/raw/logs/2026-11-14_zax_shaman-vs-nikolais_breach-soulrend_mtfwoA4F.txt"),
                  encoding="utf-8", errors="replace") as fh:
            log = fh.read().split("\n")
        self.assertEqual(log[187], "The swiftcurse is empowered with another 5 curses.")
        self.assertIn("curse Nikolais clumsy invoke relapse paralysis", log[221])
        self.assertEqual(log[307], "The swiftcurse is empowered with another 4 curses.")

    def test_a_plain_curse_keeps_the_charge_and_costs_a_curse(self):
        d = duel("lock")
        d.charge = 5
        cost = d.do_cmd("curse Victim asthma")
        self.assertEqual(d.charge, 5)
        self.assertAlmostEqual(cost, P["bal_curse"], places=6)

    def test_a_swiftcurse_spends_one_and_is_fast(self):
        d = duel("lock")
        d.charge = 5
        cost = d.do_cmd("swiftcurse Victim asthma")
        self.assertEqual(d.charge, 4)
        self.assertAlmostEqual(cost, P["bal_swift"], places=6)


class Smoke(unittest.TestCase):
    def test_shipped_tzantza_kills_a_monk(self):
        c = S.cell(picker("tzantza"), P, R, VICTIMS["Monk"], 10, 1)
        self.assertGreater(c["kill"], 0.5)

    def test_shipped_lock_kills_only_with_the_seal(self):
        on = S.cell(picker("lock"), P, R, VICTIMS["Depthswalker"], 20, 1)
        self.assertGreater(on["kill"], 0.0)
        off = S.cell(picker("lock+noseal"), P, R, VICTIMS["Depthswalker"], 20, 1)
        self.assertEqual(off["kill"], 0.0)

    def test_the_same_seed_gives_the_same_fight(self):
        a = duel("tzantza", seed=7).run()
        b = duel("tzantza", seed=7).run()
        self.assertEqual((a.dead, round(a.t, 6), a.count), (b.dead, round(b.t, 6), b.count))


class VictimTree(unittest.TestCase):
    """--victim-tree (kb/combat/fights/2026-12-17_sprucebruce_vs-shaman-amranu.md): "now" is CURING TREE ON and the
    default; a hold policy keeps the tree until its lock pieces stand."""

    def test_the_policies(self):
        three = {"impatience", "anorexia", "asthma"}
        self.assertTrue(S.tree_allowed("now", set()))
        self.assertFalse(S.tree_allowed("near", {"asthma", "weariness"}))
        self.assertTrue(S.tree_allowed("near", {"asthma", "anorexia"}))
        self.assertTrue(S.tree_allowed("near3", three))
        self.assertFalse(S.tree_allowed("all4", three))
        self.assertTrue(S.tree_allowed("all4", three | {"slickness"}))
        self.assertFalse(S.tree_allowed("softlock", {"asthma", "anorexia", "impatience"}))
        self.assertTrue(S.tree_allowed("softlock", {"asthma", "anorexia", "bloodfire"}))

    def test_now_is_the_default(self):
        a = duel("adaptive", seed=3).run()
        b = S.Duel(picker("adaptive"), dict(P), R, VICTIMS["Monk"], 3, tree="now").run()
        self.assertEqual((a.dead, round(a.t, 6), a.count), (b.dead, round(b.t, 6), b.count))
        self.assertGreater(a.count.get("victim_tree", 0), 0)

    def test_a_hold_keeps_the_tree(self):
        # The victim touches the tree only with all four pieces up; with the hook gone it trees as often as "now".
        now = sum(S.Duel(picker("adaptive"), dict(P), R, VICTIMS["Monk"], s).run().count.get("victim_tree", 0)
                  for s in range(1, 6))
        held = sum(S.Duel(picker("adaptive"), dict(P), R, VICTIMS["Monk"], s, tree="all4").run().count.get("victim_tree", 0)
                   for s in range(1, 6))
        self.assertGreater(now, 10)
        self.assertLess(held, now / 4)


if __name__ == "__main__":
    unittest.main(verbosity=1)
