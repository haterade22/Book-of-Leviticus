#!/usr/bin/env python3
"""tools/sim/dragon/dragon_sim.py: a 2-seed smoke run exits 0 with its MODEL table, the simulator runs the SHIPPED route
module (src_new/.../dragon/001_Dragon_Kill_Routes.lua) and its constants, the first round opens as the code does (the
curse gives impatience, the rend asthma: paralysis last), the old `rag` opens with curare, and every parameter of
params.json is registered in tools/sim/sources.json.

    python -B tools/test_dragon_sim.py
"""
import contextlib
import io
import json
import os
import re
import sys
import unittest

sys.dont_write_bytecode = True
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools", "sim", "dragon"))
sys.path.insert(0, os.path.join(ROOT, "tools"))
os.chdir(ROOT)

try:
    import lupa.lua51  # noqa: F401
except ImportError:  # pragma: no cover
    print("NOT RUN: tools/test_dragon_sim.py needs lupa with Lua 5.1", file=sys.stderr)
    sys.exit(2)

import dragon_sim  # noqa: E402

# The shipped file, named here and not taken from dragon_sim (the Serpent review's F4: a test that reads the path through
# the module under test passes when the sim loads another file).
SHIPPED = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "levi_scripts", "dragon",
                       "001_Dragon_Kill_Routes.lua")


def run(argv):
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        code = dragon_sim.main(argv)
    return code, out.getvalue()


class Smoke(unittest.TestCase):
    def test_two_seed_run(self):
        code, text = run(["--seeds", "2", "--fork", "zz", "--fork", "kf", "--victim", "monk"])
        self.assertEqual(code, 0)
        self.assertIn("MODEL (UNCHECKED)", text.splitlines()[0])
        self.assertIn("== INDOORS ==", text)
        self.assertIn("== OUTDOORS ==", text)
        self.assertTrue(any(l.startswith("monk") for l in text.splitlines()), text)


class ShippedModule(unittest.TestCase):
    def test_the_sim_runs_the_constants_of_the_shipped_file(self):
        with open(SHIPPED, encoding="utf-8") as fh:
            src = fh.read()
        sim = dragon_sim.Sim()
        for name in ("REND", "CURSE_DELAY", "DEVOUR_AFTER", "LOCK_ROUND"):
            m = re.search(r"^R\.%s = ([\d.]+)\s*$" % name, src, re.M)
            self.assertIsNotNone(m, "R.%s is not a number literal in %s" % (name, SHIPPED))
            self.assertEqual(float(getattr(sim.R, name)), float(m.group(1)), name)
        self.assertEqual(os.path.normcase(os.path.abspath(dragon_sim.ROUTES_LUA)), os.path.normcase(SHIPPED))
        order = re.search(r"^R\.ORDER = \{(.*)\}\s*$", src, re.M).group(1)
        self.assertEqual([s.strip().strip('"') for s in order.split(",")],
                         [sim.R.ORDER[i] for i in range(1, len(sim.R.ORDER) + 1)])


class Openings(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.sim = dragon_sim.Sim()

    def first(self, fork):
        return self.sim.run(fork, "monk", 1, False, 10.0)["log"][0]

    def test_the_build_opens_curse_impatience_rend_asthma(self):
        line = self.first("zz")
        self.assertIn("venom asthma", line)
        self.assertIn("curse impatience", line)

    def test_the_old_rag_opens_with_curare(self):
        self.assertIn("venom paralysis", self.first("rag"))


class Registered(unittest.TestCase):
    def test_every_parameter_has_a_ledger_entry(self):
        with open(os.path.join(ROOT, "tools", "sim", "dragon", "params.json"), encoding="utf-8") as fh:
            params = [k for k in json.load(fh) if not k.startswith("_")]
        with open(os.path.join(ROOT, "tools", "sim", "sources.json"), encoding="utf-8") as fh:
            ledger = {p["id"]: p for p in json.load(fh)["params"]}
        for k in params:
            entry = ledger.get("dragon_sim." + k)
            self.assertIsNotNone(entry, "dragon_sim.%s is not in tools/sim/sources.json" % k)
            self.assertEqual(entry["site"], "tools/sim/dragon/params.json")
            self.assertTrue(entry.get("sources") or entry.get("model"), k)
        for k in ("REND", "CURSE_DELAY", "DEVOUR_AFTER", "LOCK_ROUND"):
            self.assertIn("dragon_routes." + k, ledger)
        for k in ("KILL_SUN", "KILL_LIGHTWALL", "TICK_SUN", "TICK_LIGHTWALL", "PARA_TICK"):
            self.assertIn("darkshade_clock." + k, ledger)


if __name__ == "__main__":
    unittest.main()
