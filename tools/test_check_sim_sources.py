#!/usr/bin/env python3
"""Tests of gate sim-sources (tools/check_sim_sources.py): the real tree passes, and each kind of breach fails, the seeded
one included (a cited kb line changed in a copy of the tree)."""

import contextlib
import io
import json
import os
import shutil
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import check_sim_sources as c  # noqa: E402

ROOT = os.path.dirname(HERE)


def write(root, rel, text):
    path = os.path.join(root, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)


def gate(root):
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        code = c.main(["--root", root])
    return code, buf.getvalue()


class Parse(unittest.TestCase):
    def test_the_forms_of_a_source(self):
        got = c.parse_sources("kb/a.md:42,59-66; kb/raw/x.log:367-376 (the first), 459-467 (min); tools/sim/victim.lua (V.clock)")
        self.assertEqual(got, [("kb/a.md", [(42, 42), (59, 66)]), ("kb/raw/x.log", [(367, 376), (459, 467)]),
                               ("tools/sim/victim.lua", None)])

    def test_a_json_source_takes_its_key(self):
        self.assertEqual(c.parse_sources("kb/mechanics/clocks.json, clocks.rebounding (n=528)"),
                         [("kb/mechanics/clocks.json", "clocks.rebounding")])
        self.assertEqual(c.parse_sources("kb/sim/events.json race[]: the delay"), [("kb/sim/events.json", "race[]")])
        self.assertEqual(c.json_at({"census": {"az": 1}}, "census.<log>.x"), {"az": 1})
        self.assertIsNone(c.json_at({"a": 1}, "b.c"))

    def test_an_explicit_key_that_resolves_to_nothing_is_an_error_not_the_whole_file(self):
        d = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, d)
        os.makedirs(os.path.join(d, "kb"))
        with open(os.path.join(d, "kb", "r.json"), "w", encoding="utf-8") as fh:
            json.dump({"rules": {"clock.salt": {"s": 1}}}, fh)
        text, err = c.passage(d, "kb/r.json", "#clock.salt")
        self.assertIsNone(text)
        self.assertIn("resolves to nothing", err)
        self.assertIsNone(c.passage(d, "kb/r.json", "#rules")[1])
        self.assertIsNotNone(c.passage(d, "kb/r.json", "clock.salt")[0])  # a prose key keeps the whole-file fallback

    def test_the_ledger_form(self):
        self.assertEqual(c.parse_given(["kb/a.md:3-5,9", "kb/b.json#x.y", "kb/c.txt"]),
                         [("kb/a.md", [(3, 5), (9, 9)]), ("kb/b.json", "#x.y"), ("kb/c.txt", None)])

    def test_the_scan(self):
        py = 'A_B = 1.5\nCFG = {"x": 1, "y": "z", "f": False}\nLINES = [("r", "^x", True)]\nlower = 3\nNAME = "s"\n'
        self.assertEqual(c.scan_py(py, "m"), ["m.A_B", "m.CFG.x", "m.CFG.f"])
        lua = "local V = {}\nlocal KEY = 3\nV.MIN = 0.1\nlocal NAMES = { \"a\" }\nlocal x = 2\nF.TAIL = 1 -- a comment\n"
        self.assertEqual(c.scan_lua(lua, "v"), ["v.KEY", "v.MIN", "v.TAIL"])


class Mini(unittest.TestCase):
    """A tree of four files: one rule with a kb source, one soft rule, one code constant."""

    def setUp(self):
        self.root = tempfile.mkdtemp(prefix="simsrc_")
        self.scan = c.SCAN
        c.SCAN = (("tools/sim/a.lua", "a", "lua"),)
        write(self.root, "kb/x.md", "one\nThe eat takes one at random.\nthree\n")
        write(self.root, "tools/sim/a.lua", "local A = {}\nA.GAP = 1.83\nreturn A\n")
        self.rules = {"rules": [
            {"id": "eat.pick", "value": "random", "tag": "READ", "source": "kb/x.md:2"},
            {"id": "tree.policy", "value": "now", "alt": ["hold"], "tag": "ASSUMED", "source": "tools/sim/a.lua (A)",
             "note": "a choice"}]}
        write(self.root, c.RULES_HAND, json.dumps(self.rules))
        self.ledger = {"params": [{"id": "a.GAP", "site": "tools/sim/a.lua", "anchor": "A.GAP = 1.83",
                                   "sources": ["kb/x.md:2"]}], "stamps": {}}
        write(self.root, c.LEDGER, json.dumps(self.ledger))
        with contextlib.redirect_stdout(io.StringIO()):
            c.main(["--root", self.root, "--stamp-changed", "--by", "test"])

    def tearDown(self):
        c.SCAN = self.scan
        shutil.rmtree(self.root)

    def test_a_stamped_tree_passes(self):
        code, out = gate(self.root)
        self.assertEqual(code, 0, out)
        self.assertIn("3 parameters (2 rules, 1 code): 2 sourced in kb, 1 model choices, 0 unsourced", out)

    def test_a_changed_kb_line_fails_and_names_the_parameters(self):
        write(self.root, "kb/x.md", "one\nThe eat takes the top priority.\nthree\n")
        code, out = gate(self.root)
        self.assertEqual(code, 1)
        self.assertIn("CHANGED rule:eat.pick", out)
        self.assertIn("CHANGED a.GAP", out)
        self.assertIn("--stamp rule:eat.pick", out)
        # The re-check: stamp, and it passes again.
        with contextlib.redirect_stdout(io.StringIO()):
            c.main(["--root", self.root, "--stamp", "rule:eat.pick", "a.GAP", "--by", "test"])
        self.assertEqual(gate(self.root)[0], 0)

    def test_a_line_moved_by_an_insert_above_fails(self):
        write(self.root, "kb/x.md", "zero\none\nThe eat takes one at random.\nthree\n")
        code, out = gate(self.root)
        self.assertEqual(code, 1)
        self.assertIn("CHANGED rule:eat.pick", out)

    def test_a_cited_line_of_a_generated_file_needs_a_key_and_a_shift_is_caught(self):
        gen = c.GENERATED
        c.GENERATED = gen + ("kb/g.md",)
        try:
            write(self.root, "kb/g.md", "| head |\n| DSTAB | all | 209 |\n| Engage | all | 3 |\n")
            self.ledger["params"][0]["sources"] = ["kb/g.md:2"]
            write(self.root, c.LEDGER, json.dumps(self.ledger))
            code, out = gate(self.root)
            self.assertEqual(code, 1)
            self.assertIn("UNANCHORED a.GAP: kb/g.md:2", out)
            self.ledger["anchors"] = {"kb/g.md:2": "| DSTAB | all |"}
            write(self.root, c.LEDGER, json.dumps(self.ledger))
            with contextlib.redirect_stdout(io.StringIO()):
                c.main(["--root", self.root, "--stamp-changed", "--by", "test"])
            self.assertEqual(gate(self.root)[0], 0)
            # A regeneration inserts a row above: line 2 now holds another row. Re-stamping alone must not hide it.
            write(self.root, "kb/g.md", "| head |\n| Engage | all | 3 |\n| DSTAB | all | 209 |\n")
            with contextlib.redirect_stdout(io.StringIO()):
                c.main(["--root", self.root, "--stamp-changed", "--by", "test"])
            code, out = gate(self.root)
            self.assertEqual(code, 1)
            self.assertIn("MOVED a.GAP: kb/g.md:2 no longer holds '| DSTAB | all |'", out)
        finally:
            c.GENERATED = gen

    def test_a_cited_line_past_the_end_is_gone(self):
        write(self.root, "kb/x.md", "one\n")
        code, out = gate(self.root)
        self.assertIn("GONE rule:eat.pick: kb/x.md:2-2: past the end", out)

    def test_a_rule_with_code_only_is_unsourced_unless_a_model_choice(self):
        self.rules["rules"].append({"id": "label", "value": "x", "tag": "READ", "source": "tools/kb_replay.py:1"})
        write(self.root, c.RULES_HAND, json.dumps(self.rules))
        write(self.root, "tools/kb_replay.py", "x = 1\n")
        with contextlib.redirect_stdout(io.StringIO()):
            c.main(["--root", self.root, "--stamp", "rule:label", "--by", "test"])
        code, out = gate(self.root)
        self.assertEqual(code, 1)
        self.assertIn("UNSOURCED rule:label", out)
        self.ledger = json.load(open(os.path.join(self.root, c.LEDGER), encoding="utf-8"))
        self.ledger["rule_model"] = {"rule:label": "our own label"}
        write(self.root, c.LEDGER, json.dumps(self.ledger))
        code, out = gate(self.root)
        self.assertEqual(code, 0, out)
        self.assertIn("2 model choices, 0 unsourced", out)

    def test_a_changed_value_breaks_its_anchor(self):
        write(self.root, "tools/sim/a.lua", "local A = {}\nA.GAP = 1.90\nreturn A\n")
        code, out = gate(self.root)
        self.assertIn("GONE a.GAP: the anchor 'A.GAP = 1.83' is not in tools/sim/a.lua", out)

    def test_a_changed_rule_value_needs_a_review(self):
        self.rules["rules"][0]["value"] = "top"
        write(self.root, c.RULES_HAND, json.dumps(self.rules))
        code, out = gate(self.root)
        self.assertIn("CHANGED rule:eat.pick", out)

    def test_a_new_constant_is_unlisted_and_a_removed_one_stale(self):
        write(self.root, "tools/sim/a.lua", "local A = {}\nA.GAP = 1.83\nlocal FLOOR = 1.5\nreturn A\n")
        code, out = gate(self.root)
        self.assertIn("UNLISTED a.FLOOR", out)
        self.rules["rules"].pop()
        write(self.root, c.RULES_HAND, json.dumps(self.rules))
        code, out = gate(self.root)
        self.assertIn("STALE rule:tree.policy", out)


class RealTree(unittest.TestCase):
    def test_the_tree_passes(self):
        code, out = gate(ROOT)
        self.assertEqual(code, 0, out)

    def test_every_scanned_simulator_file_is_read(self):
        for path, _, _ in c.SCAN:
            self.assertTrue(os.path.isfile(os.path.join(ROOT, path)), path)

    def test_the_seeded_breach_fails(self):
        # A copy of every file the gate reads, with foundations.md item 6 (the aurum count behind ssc.phi) changed.
        ledger, hand = c.load(ROOT)
        files = {c.LEDGER, c.RULES_HAND} | {p for p, _, _ in c.SCAN}
        for p in c.parameters(ROOT, ledger, hand):
            files |= {path for path, _ in p["sources"]} | {p["site"]}
        tmp = tempfile.mkdtemp(prefix="simsrc_seed_")
        try:
            for rel in files:
                if os.path.isfile(os.path.join(ROOT, rel)):
                    os.makedirs(os.path.dirname(os.path.join(tmp, rel)), exist_ok=True)
                    shutil.copyfile(os.path.join(ROOT, rel), os.path.join(tmp, rel))
            self.assertEqual(gate(tmp)[0], 0)
            path = os.path.join(tmp, "kb", "mechanics", "foundations.md")
            with open(path, encoding="utf-8") as fh:
                text = fh.read()
            self.assertIn("aurum took asthma 16, weariness 8", text)
            with open(path, "w", encoding="utf-8", newline="\n") as fh:
                fh.write(text.replace("aurum took asthma 16, weariness 8", "aurum took asthma 9, weariness 15"))
            code, out = gate(tmp)
            self.assertEqual(code, 1)
            self.assertIn("CHANGED rule:ssc.phi", out)
            self.assertIn("CHANGED kb_sim.BASE_ENV.phi", out)
        finally:
            shutil.rmtree(tmp)


if __name__ == "__main__":
    unittest.main(verbosity=1)
