#!/usr/bin/env python3
"""Tests for the live opponent model's Python side: the data generator (tools/opponent_live_data.py) and the replay
(tools/opponent_live.py) that runs the shipped Lua module over the filed logs against the offline learner.

    python -B tools/test_opponent_live.py

Exit status: 0 = passed, 1 = a failure, 2 = NOT RUN (no lupa).
"""
import io
import os
import sys
import re
import unittest
from contextlib import redirect_stdout

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import opponent_live as ol  # noqa: E402
import opponent_live_data as old  # noqa: E402
import opponent_model as om  # noqa: E402

HEAD = "# LEVI fight log | version 4.7.700 | started 2026-12-17 08:00:00 | opponent Bob | our class Apostate | started by hand | rounds raw\n"


def slurp(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def quiet(fn, *a):
    buf = io.StringIO()
    with redirect_stdout(buf):
        rc = fn(*a)
    return rc, buf.getvalue()


class Data(unittest.TestCase):
    def test_the_data_script_is_current(self):
        rc, out = quiet(old.main, ["--check"])
        self.assertEqual(rc, 0, out)

    def test_a_line_becomes_one_lua_pattern_with_a_pronoun_slot(self):
        rx = om._line_regex('"X hunches his shoulders and lets out a soft hiss."')
        pat, prefix = old.line_pattern(rx)
        self.assertFalse(prefix)
        self.assertEqual(pat, "^{T} hunches %a+ shoulders and lets out a soft hiss%.$")

    def test_any_pronoun_matches_and_the_verb_takes_either_number(self):
        # Review of ov-int, HIGH 2, and the maintainer (2026-12-17): any pronoun, "not matter the sex". Captured:
        # "as she grows less pale" (kb/raw/logs/2026-10-27_shikudo-group-mhaldor.txt:2599), "as he grows" (Xarthus).
        # The they-lines are UNCAPTURED, written by analogy.
        rx = om._line_regex('"A look of relief comes over X as he grows less pale."')
        self.assertEqual(old.line_pattern(rx)[0], "^A look of relief comes over {T} as %a+ grows? less pale%.$")
        learner = om._compile(rx, "Bob")
        for line in ("A look of relief comes over Bob as he grows less pale.",
                     "A look of relief comes over Bob as she grows less pale.",
                     "A look of relief comes over Bob as they grow less pale."):          # UNCAPTURED
            self.assertRegex(line, learner)
        self.assertNotRegex("A look of relief comes over Bob as she grows less pale and tired.", learner)
        rx = om._line_regex('"A slight tightening of the eyes is the only sign X makes that he has made a great effort of will."')
        self.assertIn("that %a+ ha[sv]e? made", old.line_pattern(rx)[0])
        self.assertRegex("A slight tightening of the eyes is the only sign Bob makes that they have made a great effort "
                         "of will.", om._compile(rx, "Bob"))                                  # UNCAPTURED
        text = old.render()
        self.assertIn('blockGroups = {{"brokenleftarm", "brokenrightarm"}}', text)

    def test_a_prefix_line_stays_a_prefix(self):
        rx = om._line_regex('"The fiery outer layers of X fall away, turning to dust..."')
        pat, prefix = old.line_pattern(rx)
        self.assertTrue(prefix)
        self.assertEqual(pat, "^The fiery outer layers of {T} fall away, turning to dust")

    def test_regex_text_the_converter_cannot_spell_out_fails(self):
        with self.assertRaises(ValueError):
            old.line_pattern(r"^{T} (?:eats|drinks) something\.$")


@unittest.skipIf(ol.lupa is None, "no lupa")
class Replay(unittest.TestCase):
    def run_rows(self, *rows):
        meta, r = om.parse_log(io.StringIO(HEAD + "\n".join(rows) + "\n"))
        lua = ol.runtime()
        st = ol.feed(lua, meta, r, None)
        lua.globals().ataxiaOpponent.endFight("Bob")
        layers = om.Layers()
        _, L, gaps = ol.offline(layers, meta, r, float(lua.globals().ataxiaOpponent.FIGHT_GAP))
        return L, gaps, st

    def test_parity_on_a_small_log(self):
        L, gaps, st = self.run_rows(
            "08:00:01.000 +tar paralysis asthma",
            "08:00:01.600 | Bob eats a bloodroot leaf.",
            "08:00:03.200 | Bob eats a piece of kelp.",
            "08:00:04.000 +tar clumsiness weariness",
            "08:00:04.700 | Bob eats a piece of kelp.",
            "08:00:06.300 | Bob eats a piece of kelp.")
        self.assertEqual(ol.compare(L, gaps, st), [])
        self.assertEqual(ol.votes_lua(st)["strong"], {"eat": {"paralysis>asthma": 1}})

    def test_parity_on_every_filed_log(self):
        rc, out = quiet(ol.main, [])
        self.assertEqual(rc, 0, out[-3000:])
        m = re.search(r"parity: (\d+) of (\d+) logs", out)
        self.assertIsNotNone(m, out[-500:])
        self.assertGreaterEqual(int(m.group(1)), 1, "no log was in parity: " + out[-500:])
        self.assertEqual(m.group(1), m.group(2), out[-500:])

    def test_the_parity_check_bites_a_broken_port(self):
        # Break-back of the check itself: a live module that takes a landing 1 s sooner as "seen" votes where the
        # learner does not, and the replay says FAIL.
        orig = ol.runtime

        def broken():
            lua = orig()
            lua.execute("ataxiaOpponent.REACT_MARGIN = 0.0")
            return lua
        ol.runtime = broken
        try:
            L, gaps, st = self.run_rows(
                "08:00:01.000 +tar paralysis asthma",
                "08:00:01.100 | Bob eats a bloodroot leaf.")
            self.assertNotEqual(ol.compare(L, gaps, st), [])
        finally:
            ol.runtime = orig

    def test_a_fight_gap_starts_a_new_fight_on_both_sides(self):
        L, gaps, st = self.run_rows(
            "08:00:01.000 +tar paralysis asthma",
            "08:05:01.600 | Bob eats a bloodroot leaf.")
        self.assertEqual(ol.compare(L, gaps, st), [])
        self.assertEqual(L.unexplained and len(L.unexplained), 1)   # paralysis was forgotten with the old fight

    def test_events_the_module_registers_are_raised_by_their_owners(self):
        src = slurp(ol.MODEL)
        owners = {"tar afflicted": "src_new/scripts/levi_ataxia/levi/ataxia/017_Affliction_Management.lua",
                  "self limb damaged": "src_new/scripts/levi_ataxia/levi/ataxia/self_limb_tracking/002_Track_The_Damage.lua",
                  "attacker class detected": "src_new/scripts/levi_ataxia/levi/levi_scripts/class_detect/001_Class_Detect_Engine.lua"}
        for ev, path in owners.items():
            self.assertIn('on("%s"' % ev, src)
            self.assertIn('raiseEvent("%s"' % ev, slurp(os.path.join(ROOT, path)))


if __name__ == "__main__":
    if ol.lupa is None:
        print("NOT RUN: tools/test_opponent_live.py needs lupa with Lua 5.1")
        sys.exit(2)
    res = unittest.main(exit=False, verbosity=1).result
    sys.exit(0 if res.wasSuccessful() else 1)
