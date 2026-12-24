#!/usr/bin/env python3
"""tools/player_stats.py: only the allowed keys go out, a personal text stops the run, the same input gives the same bytes."""
import contextlib
import io
import json
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import player_stats as P

NAMES = P.maintainer_names()


def source(**more):
    ins = {"made": 1798057803, "head": "analysis of 3 wades, 2026-12-23 14:45", "affn": 40, "affw": 3,
           "dmg": [{"from": 1, "n": 55, "share": {"Fire": 0.5}}], "off": {"Magi": [{"from": 1, "n": 9}]},
           "top": ["your death"], "news": {"lines": ["x"]}, "waves": {"w": "x"}, "armour": {"Magi": []},
           "boons": {"Cleave": "x"}, "bstat": {}, "brand_new_key": {"a": 1}}
    ins.update(more)
    return ins


class Stats(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.src = os.path.join(self.tmp.name, "insights.json")
        self.out = os.path.join(self.tmp.name, "levi-stats.json")

    def run_tool(self, ins=None, *args):
        if ins is not None:
            with open(self.src, "w", encoding="utf-8") as f:
                json.dump(ins, f)
        said = io.StringIO()
        with contextlib.redirect_stdout(said):
            code = P.main(list(args) or ["--from", self.src, "--out", self.out])
        return code, said.getvalue()

    def made(self):
        with open(self.out, "rb") as f:
            return f.read()

    def test_only_the_allowed_keys_go_out(self):
        self.assertEqual(self.run_tool(source())[0], 0)
        data = json.loads(self.made())
        self.assertEqual(sorted(data), ["affn", "affw", "dmg", "format", "made", "off", "ripples", "wades"])
        self.assertEqual((data["format"], data["wades"], data["ripples"], data["made"]), (1, 3, 55, "2026-12-23"))
        for never in ("top", "news", "head", "waves", "armour"):
            self.assertNotIn(never, P.ALLOWED)

    def test_the_same_input_gives_the_same_bytes_and_passes_the_check(self):
        self.run_tool(source())
        first = self.made()
        ins = source()
        self.run_tool({k: ins[k] for k in reversed(list(ins))})
        self.assertEqual(self.made(), first)
        self.assertEqual(self.run_tool(None, "--check", "--out", self.out)[0], 0)

    def test_a_null_is_left_out(self):
        self.run_tool(source(focus={"Magi": {"rate": None, "n": 1}}))
        self.assertEqual(json.loads(self.made())["focus"], {"Magi": {"n": 1}})

    def test_a_personal_text_stops_the_run_and_is_not_said(self):
        name = sorted(NAMES)[0].title()
        home = "C:" + "\\" + "Users" + "\\" + "somebody" + "\\" + "x"
        cases = {"character-name": "the hits of %s" % name, "email": "ask somebody" + "@" + "mail.net",
                 "path": home, "file": "see death_1.log", "date-and-time": "on 2026-12-23 14:45"}
        for what, text in cases.items():
            for ins in (source(procs={"Magi": {"Cleave": text}}), source(procs={"Magi": {text: "1"}})):
                code, said = self.run_tool(ins)
                self.assertEqual(code, 1, what)
                self.assertIn("procs.Magi", said, what)
                self.assertNotIn(text, said, what)
                self.assertFalse(os.path.exists(self.out), what)

    def test_a_character_of_the_wade_journals_is_personal(self):
        with open(os.path.join(self.tmp.name, "w.jsonl"), "w", encoding="utf-8") as f:
            f.write(json.dumps({"e": "open", "name": "Zzalt"}) + "\n")
        self.assertEqual(self.run_tool(source(procs={"Magi": {"Cleave": "Zzalt: 1"}}))[0], 1)

    def test_check_refuses_a_key_that_is_not_allowed_and_a_personal_text(self):
        self.run_tool(source())
        good = json.loads(self.made())
        name = sorted(NAMES)[0]
        for extra in ({"top": ["x"]}, {"armour": {}}, {"later": 1}, {"procs": {"Magi": {"a": name}}}, {"format": 2}, {"made": "9999-99-99"},
                      {"made": "2099-01-01"}, {"made": "2026-1-2"}, {"made": 5}):
            with open(self.out, "wb") as f:
                f.write(P.dump(dict(good, **extra)))
            self.assertEqual(self.run_tool(None, "--check", "--out", self.out)[0], 1, list(extra))

    def test_the_source_is_the_file_that_older_tools_never_write(self):
        wades = os.path.join(self.tmp.name, "prof", "wades")
        os.makedirs(wades)
        with self.assertRaises(P.Refused):
            P.newest_source(self.tmp.name)
        for name in ("insights-2.json", "insights.json"):          # the older name is the newer file
            with open(os.path.join(wades, name), "w") as f:
                f.write("{}")
        os.utime(os.path.join(wades, "insights-2.json"), (1000, 1000))
        self.assertEqual(os.path.basename(P.newest_source(self.tmp.name)), "insights-2.json")
        os.remove(os.path.join(wades, "insights-2.json"))
        self.assertEqual(os.path.basename(P.newest_source(self.tmp.name)), "insights.json")

    def test_the_file_in_the_tree_is_clean(self):
        self.assertEqual(P.check(os.path.join(P.ROOT, P.OUT), NAMES), [])


if __name__ == "__main__":
    unittest.main()
