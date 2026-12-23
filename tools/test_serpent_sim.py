#!/usr/bin/env python3
"""tools/sim/serpent/serpent_sim.py: a 2-seed smoke run exits 0 with its MODEL table, the simulator runs the SHIPPED route
module (src_new/.../serpent/004_Serpent_Kill_Routes.lua), the forks open as the code does (vv darkshade first everywhere,
the built fork darkshade first only outdoors), and every parameter of params.json is registered in tools/sim/sources.json.

    python -B tools/test_serpent_sim.py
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
sys.path.insert(0, os.path.join(ROOT, "tools", "sim", "serpent"))
sys.path.insert(0, os.path.join(ROOT, "tools"))
os.chdir(ROOT)

try:
    import lupa.lua51  # noqa: F401
except ImportError:  # pragma: no cover
    print("NOT RUN: tools/test_serpent_sim.py needs lupa with Lua 5.1", file=sys.stderr)
    sys.exit(2)

import serpent_sim  # noqa: E402


def run(argv):
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        code = serpent_sim.main(argv)
    return code, out.getvalue()


class Smoke(unittest.TestCase):
    def test_two_seed_run(self):
        code, text = run(["--seeds", "2", "--fork", "zz", "--fork", "vvkf", "--victim", "monk"])
        self.assertEqual(code, 0)
        self.assertIn("MODEL (UNCHECKED)", text.splitlines()[0])
        self.assertIn("== INDOORS ==", text)
        self.assertIn("== OUTDOORS ==", text)
        self.assertTrue(any(l.startswith("monk") for l in text.splitlines()), text)


# The shipped file, named here and not taken from serpent_sim (the review of wave B2, F4: the test read the path and the
# values through the module under test, so a sim that loaded another file would still pass).
SHIPPED = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "levi_scripts", "serpent",
                       "004_Serpent_Kill_Routes.lua")


class ShippedModule(unittest.TestCase):
    def test_the_sim_runs_the_constants_of_the_shipped_file(self):
        with open(SHIPPED, encoding="utf-8") as fh:
            src = fh.read()
        sim = serpent_sim.Sim()
        for name in ("ROUND", "LOCK_ROUND", "EXECUTE_AFTER", "DARK_MODE_MAX"):
            m = re.search(r"^R\.%s = ([\d.]+)\s*$" % name, src, re.M)
            self.assertIsNotNone(m, "R.%s is not a number literal in %s" % (name, SHIPPED))
            self.assertEqual(float(getattr(sim.R, name)), float(m.group(1)), name)
        self.assertEqual(os.path.normcase(os.path.abspath(serpent_sim.ROUTES_LUA)), os.path.normcase(SHIPPED))


class Openings(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.sim = serpent_sim.Sim()

    def first(self, fork, outdoors):
        r = self.sim.run(fork, "runewarden", 1, outdoors, 30.0)
        return r["log"][0]

    def test_vv_as_shipped_puts_darkshade_first_indoors_too(self):
        self.assertIn("dstab darkshade", self.first("vv", False))

    def test_the_built_fork_is_darkshade_first_only_outdoors(self):
        self.assertIn("dstab darkshade", self.first("vvkf", True))
        self.assertNotIn("darkshade", self.first("vvkf", False))

    def test_zz_as_shipped_never_leads_with_darkshade(self):
        self.assertNotIn("darkshade", self.first("zz", True))
    def test_the_adaptive_fork_never_leads_with_the_class_venom_before_paralysis(self):
        # review 2026-12-17, HIGH 5: with the kelp pieces first, curare comes before the class venom, never after it
        # (before the fix an Alchemist opened "dstab aconite xentio" and a Monk "dstab vernalius kalmia")
        self.assertNotIn("aconite", self.first_of("zzad", "alchemist", False))
        self.assertNotIn("dstab vernalius", self.first_of("zzad", "monk", False))
        self.assertIn("dstab kalmia vernalius", self.first_of("zzad", "monk", False))

    def first_of(self, fork, victim, outdoors):
        return self.sim.run(fork, victim, 1, outdoors, 20.0)["log"][0]

    def test_the_build_leads_with_darkshade_only_where_it_kills_soon(self):
        # The darkshade clock (2026-12-17): outdoors by day with no wall darkshade takes 60 s and vvad runs the lock;
        # with a lightwall (22 s) it leads with darkshade, indoors too. Break-back: vvad's old rule (outdoors ->
        # darkshade mode) fails the first assertion.
        self.sim.lightwall = False
        self.assertNotIn("darkshade", self.first("vvad", True))
        self.sim.lightwall = True
        try:
            self.assertIn("dstab darkshade", self.first("vvad", True))
            self.assertIn("dstab darkshade", self.first("vvad", False))
        finally:
            self.sim.lightwall = False

    def test_the_kill_time_is_the_shipped_clock(self):
        self.assertEqual(self.sim.kill_time(True), 60)
        self.sim.lightwall = True
        try:
            self.assertEqual(self.sim.kill_time(False), 22)
        finally:
            self.sim.lightwall = False
        self.assertIsNone(self.sim.kill_time(False))
        self.assertEqual(self.sim.kill_time(True, 27), 27)
        self.sim.kill_time(True)          # the setting is cleared again


class Registered(unittest.TestCase):
    def test_every_parameter_has_a_ledger_entry(self):
        with open(os.path.join(ROOT, "tools", "sim", "serpent", "params.json"), encoding="utf-8") as fh:
            params = [k for k in json.load(fh) if not k.startswith("_")]
        with open(os.path.join(ROOT, "tools", "sim", "sources.json"), encoding="utf-8") as fh:
            ledger = {p["id"]: p for p in json.load(fh)["params"]}
        for k in params:
            entry = ledger.get("serpent_sim." + k)
            self.assertIsNotNone(entry, "serpent_sim.%s is not in tools/sim/sources.json" % k)
            self.assertEqual(entry["site"], "tools/sim/serpent/params.json")
            self.assertTrue(entry.get("sources") or entry.get("model"), k)


if __name__ == "__main__":
    unittest.main()
