#!/usr/bin/env python3
"""Tests for tools/blocked_hits_census.py: the gate passes the real tree, and fails on a block line that names us with no
stamping trigger, on a row whose kb/raw source does not hold its line, and on a hit counter with no verdict.

    python -B tools/test_blocked_hits_census.py
"""
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blocked_hits_census as B  # noqa: E402


class Gate(unittest.TestCase):
    def test_real_tree_passes(self):
        self.assertEqual(B.main(["--check"]), 0)

    def test_every_row_has_a_kind_and_the_named_kinds_are_there(self):
        kinds = {r["kind"] for r in B.block_rows()}
        for k in ("rebounding", "shield", "reflection", "parry", "dodge", "miss", "curseward"):
            self.assertIn(k, kinds)

    def test_a_row_that_names_us_with_no_stamp_fails(self):
        real = B.block_rows
        try:
            B.block_rows = lambda path=B.API: real(path) + [
                {"kind": "barrier", "ours": True, "text": "Your attack splashes off {T}'s barrier.", "src": None}]
            rows, faults = B.block_table(B.triggers())
        finally:
            B.block_rows = real
        self.assertTrue(any("no live trigger stamps it" in f and "barrier" in f for f in faults), faults)

    def test_an_ambiguous_row_needs_no_own_trigger(self):
        real = B.block_rows
        try:
            B.block_rows = lambda path=B.API: [{"kind": "dodge", "ours": False, "text": "{T} sidesteps a test line.",
                                                "src": None}]
            rows, faults = B.block_table(B.triggers())
        finally:
            B.block_rows = real
        self.assertEqual(faults, [])
        self.assertIn("next-line link", rows[0]["how"])

    def test_a_wrong_source_fails(self):
        with tempfile.TemporaryDirectory() as d:
            f = os.path.join(d, "log.txt")
            with open(f, "w", encoding="utf-8") as h:
                h.write("Agathon eats a piece of kelp.\n")
            row = {"kind": "parry", "ours": False, "text": "{T} parries the attack with a deft manoeuvre.",
                   "src": f + ":1"}   # an absolute path: the temporary folder can be on another drive
            line, err = B.instance(row)
            self.assertIsNone(line)
            self.assertIn("is not", err)
            with open(f, "w", encoding="utf-8") as h:
                h.write("12:00:00.000 | Agathon parries the attack with a deft manoeuvre.\n")
            line, err = B.instance(row)
            self.assertIsNone(err)
            self.assertEqual(line, "Agathon parries the attack with a deft manoeuvre.")

    def test_no_rows_read_fails(self):
        real = B.block_rows
        try:
            B.block_rows = lambda path=B.API: []
            rows, faults = B.block_table(B.triggers())
        finally:
            B.block_rows = real
        self.assertTrue(any("no row of ataxia_BLOCK_LINES" in f for f in faults), faults)

    def test_inplace_rows_are_read(self):
        rows = {r["text"]: r for r in B.block_rows()}
        self.assertTrue(rows["You lash out at {T} with {W}, but miss."]["inplace"])
        self.assertFalse(rows["{T} parries the attack with a deft manoeuvre."]["inplace"])

    def fake(self, body, multiline=True):
        head = "\nisMultiline: '%s'\n" % ("yes" if multiline else "no")
        return [{"path": os.path.join(B.TRIG, "x", "999_Fake.lua"), "head": head, "body": body, "live": True, "pats": []}]

    def test_a_multiline_give_without_its_outcome_line_fails(self):
        rows, faults = B.stamp_table(self.fake('tarAffed("paralysis")'))
        self.assertTrue(any("without ataxia_outcomeLine" in f for f in faults), faults)
        rows, faults = B.stamp_table(self.fake('if ataxia_outcomeLine then ataxia_outcomeLine() end\ntarAffed("paralysis")'))
        self.assertEqual(faults, [])
        rows, faults = B.stamp_table(self.fake('tarAffed("paralysis")', multiline=False))
        self.assertEqual(faults, [])

    def test_a_trigger_that_gives_on_its_hit_line_is_marked_not_outcome_read(self):
        marked = B.HIT_LAST + " (its last pattern)\ntarAffed(\"paralysis\")"
        rows, faults = B.stamp_table(self.fake(marked))
        self.assertEqual(faults, [])
        rows, faults = B.stamp_table(self.fake(marked + "\nif ataxia_outcomeLine then ataxia_outcomeLine() end"))
        self.assertTrue(any("re-review N1" in f for f in faults), faults)

    def test_the_game_line_counter_is_first_on_and_counting(self):
        self.assertEqual(B.counter_check(), [])
        with tempfile.TemporaryDirectory() as d:
            g = os.path.join(d, "_groups.yaml")
            with open(B.os.path.join(B.TRIG, "_groups.yaml"), encoding="utf-8") as f:
                src = f.read()
            moved = src.replace("  - name: Game Line Counter\n", "  - name: Ataxia First\n", 1)
            with open(g, "w", encoding="utf-8") as f:
                f.write(moved)
            self.assertTrue(any("first folder" in x for x in B.counter_check(groups=g)))
            c = os.path.join(d, "001_Game_Line_Counter.lua")
            with open(B.COUNTER, encoding="utf-8") as f:
                body = f.read().replace("ataxiaTemp.gameLine = (ataxiaTemp.gameLine or 0) + 1", "")
            with open(c, "w", encoding="utf-8") as f:
                f.write(body)
            self.assertTrue(any("does not advance" in x for x in B.counter_check(counter=c)))

    def test_the_counter_is_alone_in_its_folder_single_line_and_resolves_there(self):
        with open(B.COUNTER, encoding="utf-8") as f:
            src = f.read()
        with tempfile.TemporaryDirectory() as d:
            c = os.path.join(d, "001_Game_Line_Counter.lua")
            with open(c, "w", encoding="utf-8") as f:
                f.write(src.replace("- Game Line Counter\n", "- Ataxia\n", 1))
            self.assertTrue(any("resolves to" in x for x in B.counter_check(counter=c, trig=d)))
            with open(c, "w", encoding="utf-8") as f:
                f.write(src.replace("isMultiline: 'no'", "isMultiline: 'yes'", 1))
            self.assertTrue(any("single-line" in x for x in B.counter_check(counter=c, trig=d)))
            with open(c, "w", encoding="utf-8") as f:
                f.write(src)
            with open(os.path.join(d, "000_Earlier.lua"), "w", encoding="utf-8") as f:
                f.write(src.replace("name: Game Line Counter", "name: Earlier", 1))
            self.assertTrue(any("holds other items" in x for x in B.counter_check(counter=c, trig=d)))
            os.remove(os.path.join(d, "000_Earlier.lua"))
            self.assertEqual(B.counter_check(counter=c, trig=d), [])

    def test_a_stamp_of_an_unknown_kind_fails(self):
        rows, faults = B.stamp_table(self.fake('ataxia_attackBlocked(person, "barier", "x")', multiline=False))
        self.assertTrue(any("barier" in f for f in faults), faults)

    def test_the_census_walks_the_stamping_triggers(self):
        rows, faults = B.stamp_table(B.triggers())
        names = {r[0] for r in rows}
        self.assertIn("triggers/274_Reb_Up.lua", names)
        self.assertIn("triggers/serpent/001_Doublestab.lua", names)
        self.assertEqual(faults, [])

    def test_a_counter_with_no_verdict_fails(self):
        real = dict(B.VERDICTS)
        try:
            del B.VERDICTS[("levi_scripts/shaman/028_Shaman_Offense.lua", "engine charge")]
            rows, faults = B.counter_table()
        finally:
            B.VERDICTS.clear()
            B.VERDICTS.update(real)
        self.assertTrue(any("no verdict" in f and "028_Shaman_Offense" in f for f in faults), faults)

    def test_a_verdict_with_no_site_fails(self):
        try:
            B.VERDICTS[("levi_scripts/none/000_Gone.lua", "engine charge")] = ("x", "y")
            rows, faults = B.counter_table()
        finally:
            del B.VERDICTS[("levi_scripts/none/000_Gone.lua", "engine charge")]
        self.assertTrue(any("000_Gone" in f for f in faults), faults)


if __name__ == "__main__":
    unittest.main()
