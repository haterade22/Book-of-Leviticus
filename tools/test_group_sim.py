#!/usr/bin/env python3
"""tools/sim/group/group_sim.py: a 2-seed smoke run exits 0 with its table, every parameter of params.json is registered
in tools/sim/sources.json (gate sim-sources), and the table says that its KILL column is set by MODEL numbers.

    python -B tools/test_group_sim.py
"""
import contextlib
import io
import json
import os
import sys
import unittest

sys.dont_write_bytecode = True
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools", "sim", "group"))
sys.path.insert(0, os.path.join(ROOT, "tools"))
os.chdir(ROOT)

try:
    import lupa.lua51  # noqa: F401
except ImportError:  # pragma: no cover
    print("NOT RUN: tools/test_group_sim.py needs lupa with Lua 5.1", file=sys.stderr)
    sys.exit(2)

import group_sim  # noqa: E402


class Smoke(unittest.TestCase):
    def run_sim(self, argv):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = group_sim.main(argv)
        return code, out.getvalue()

    def test_two_seed_run(self):
        code, text = self.run_sim(["--seeds", "2", "--ours", "Serpent", "--group", "aff1", "--victim", "monk",
                                   "--policy", "fixed", "--policy", "engine"])
        self.assertEqual(code, 0)
        lines = [l for l in text.splitlines() if l.strip()]
        self.assertTrue(lines, "no output")
        self.assertIn("MODEL, UNCHECKED", lines[0])
        self.assertTrue(any(l.startswith("Serpent   aff1") for l in lines), text)

    def test_alchemist_seat_runs_the_shipped_round(self):
        # Wave B3: the Alchemist seat calls class_things/007 alchemistLock.round; FIXED is the sr before B3; "solo" has no ally.
        code, text = self.run_sim(["--seeds", "2", "--ours", "Alchemist", "--group", "solo", "--group", "aff1",
                                   "--victim", "monk", "--policy", "fixed", "--policy", "engine", "--alch-phlegm", "8"])
        self.assertEqual(code, 0)
        self.assertTrue(any(l.startswith("Alchemist solo") for l in text.splitlines()), text)
        self.assertTrue(any(l.startswith("Alchemist aff1") for l in text.splitlines()), text)

    def test_kill_column_names_its_model_numbers(self):
        _, text = self.run_sim(["--seeds", "2", "--ours", "Shaman", "--group", "aff1", "--victim", "monk",
                                "--policy", "engine"])
        self.assertIn("KILL", text)
        self.assertIn("truelock_kill", text.split("KILL", 1)[1])
        self.assertIn("damage_hit", text.split("KILL", 1)[1])

    def test_trace_runs(self):
        code, text = self.run_sim(["--trace", "--ours", "Shaman", "--group", "aff2", "--victim", "monk",
                                   "--policy", "engine"])
        self.assertEqual(code, 0)
        self.assertIn("Shaman engine vs monk", text)


class Registered(unittest.TestCase):
    def test_every_parameter_has_a_ledger_entry(self):
        with open(os.path.join(ROOT, "tools", "sim", "group", "params.json"), encoding="utf-8") as fh:
            params = [k for k in json.load(fh) if not k.startswith("_")]
        with open(os.path.join(ROOT, "tools", "sim", "sources.json"), encoding="utf-8") as fh:
            ledger = {p["id"]: p for p in json.load(fh)["params"]}
        for k in params:
            entry = ledger.get("group_sim." + k)
            self.assertIsNotNone(entry, "group_sim.%s is not in tools/sim/sources.json" % k)
            self.assertEqual(entry["site"], "tools/sim/group/params.json")
            self.assertTrue(entry.get("sources") or entry.get("model"), k)


if __name__ == "__main__":
    unittest.main()
