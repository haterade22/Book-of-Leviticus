"""Tests for tools/tracker_truth.py: a small made log through the real triggers, and each verdict with its cause.

    python -B tools/test_tracker_truth.py
"""
import collections
import contextlib
import io
import os
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tracker_truth as tt  # noqa: E402

PROMPT = " P H: Full, M: Full, E: Full, W: Full cexkdb-\n"
LOG = "# LEVI fight log | opponent Bystander | our class Serpent | made by a test\n" + "".join((
    "12:00:00.000 > settarget Foeman\n",
    # A line that names an affliction, his eat (known), and a tree that proves it gone (right).
    "12:00:20.000 | Horror overcomes Foeman's face as his body stiffens into paralysis.\n", "12:00:20.001" + PROMPT,
    "12:00:20.300 | Foeman eats a bloodroot leaf.\n", "12:00:20.301" + PROMPT,
    "12:00:21.000 | Foeman touches a tree of life tattoo.\n", "12:00:21.001" + PROMPT,
    # A call of the group (a +tar row before a prompt), then a smoke: false, and the cause is the call.
    "12:00:30.000 +tar asthma\n", "12:00:30.001" + PROMPT,
    "12:00:33.000 | Foeman takes a long drag off his pipe.\n", "12:00:33.001" + PROMPT,
    # A timer's row, 40 ms before the eat that cures it: it counts for that eat.
    "12:00:40.000 +tar hypochondria\n", "12:00:40.040 | Foeman eats an argentum flake.\n", "12:00:40.041" + PROMPT,
    # Nothing known: missed with no visible cause; and under 10 s after a new target.
    "12:00:50.000 | Foeman eats a plumbum flake.\n", "12:00:50.001" + PROMPT,
    "12:01:00.000 > settarget Another\n",
    "12:01:03.000 | Another eats a plumbum flake.\n", "12:01:03.001" + PROMPT))
HORROR = "Horror overcomes Foeman's face as his body stiffens into paralysis.\n"
# Two calls whose hit line stands in the log too: the hit in front of his cure, then behind it. The third row is our own trigger's.
CALLS = LOG.split("12:00:20.000")[0] + "".join((
    "12:00:20.000 | " + HORROR, "12:00:20.001" + PROMPT,
    "12:00:20.090 | Foeman eats a bloodroot leaf.\n", "12:00:20.091" + PROMPT,
    "12:00:20.150 +tar paralysis\n", "12:00:20.151" + PROMPT,
    "12:00:40.000 | Foeman eats a bloodroot leaf.\n", "12:00:40.001" + PROMPT,
    "12:00:40.100 | " + HORROR, "12:00:40.101" + PROMPT,
    "12:00:40.200 +tar paralysis\n", "12:00:40.201" + PROMPT,
    "12:01:00.000 | Foeman eats a bloodroot leaf.\n", "12:01:00.001" + PROMPT,
    "12:01:00.500 | " + HORROR, "12:01:00.501 +tar paralysis\n", "12:01:00.502" + PROMPT))

EAT, CALLED = "Foeman eats a bloodroot leaf.\n", " +tar paralysis\n"
# The call counts his newest cure; with two hit lines before it nobody can say which hit it names.
TWICE = LOG.split("12:00:20.000")[0] + "".join((
    "12:00:20.000 | " + HORROR, "12:00:20.001" + PROMPT, "12:00:20.090 | " + EAT, "12:00:20.091" + PROMPT,
    "12:00:20.200 | Foeman touches a tree of life tattoo.\n", "12:00:20.201" + PROMPT, "12:00:20.250" + CALLED, "12:00:20.251" + PROMPT,
    "12:00:40.000 | " + HORROR, "12:00:40.001" + PROMPT, "12:00:40.090 | " + EAT, "12:00:40.091" + PROMPT,
    "12:00:40.150 | " + HORROR, "12:00:40.151" + PROMPT, "12:00:40.250" + CALLED, "12:00:40.251" + PROMPT))
# What the log's own rows gave (a call, our offense, a timer) is no hit line for the next call.
NO_LINE = LOG.split("12:00:20.000")[0] + "".join(
    "12:00:%d.000" % s + CALLED + first + "12:00:%d.100 | " % s + EAT + "12:00:%d.101" % s + PROMPT
    + "12:00:%d.200" % s + CALLED + "12:00:%d.201" % s + PROMPT
    for s, first in ((20, "12:00:20.001" + PROMPT), (35, "12:00:35.001 | A line of no trigger.\n"), (50, "12:00:50.040 | A line of no trigger.\n")))


def played(text, **how):
    with tempfile.TemporaryDirectory() as folder:
        path = os.path.join(folder, "made.log")
        with open(path, "w", encoding="utf-8") as handle:
            handle.write(text)
        return tt.play(path, **how)


class TrackerTruth(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.result = played(LOG)
        cls.rows = cls.result[2]

    def of(self, name, kind):
        return [(r[4], r[5]) for r in self.rows if r[3] == name and r[6] == kind]

    def test_no_fault_in_lua(self):
        self.assertEqual(self.result[3], [])

    def test_eats(self):
        """Each eat proves no anorexia, and that he had something that the herb cures."""
        eats = self.of("Foeman", "eat")
        self.assertEqual([v for v, a in eats if a == "anorexia"], ["right"] * 3)
        self.assertEqual([x for x in eats if x[1] != "anorexia"], [("known", "bloodroot"), ("known", "lobelia"), ("missed", "goldenseal")])

    def test_tree_and_smoke(self):
        self.assertEqual(self.of("Foeman", "tree"), [("right", "paralysis")])
        self.assertEqual(self.of("Foeman", "smoke"), [("false", "asthma")])

    def test_causes(self):
        bad = [(r[3], r[4], tt.cause(r)) for r in self.rows if r[4] in ("false", "missed")]
        self.assertEqual(bad, [("Foeman", "false", "a call of the group"), ("Foeman", "missed", "no visible cause"),
                               ("Another", "missed", "a target taken under 10 s ago")])

    def test_what_the_log_gave(self):
        self.assertEqual(self.result[1]["given"], 2)

    def test_the_table_prints_each_cause(self):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            tt.table([self.result], "false/asthma")
        text = out.getvalue()
        for part in ("1 logs", "smoke / asthma", "a call of the group", "a target taken under 10 s ago", "smoke proves false asthma, p 1.00"):
            self.assertIn(part, text)
        self.assertEqual(collections.Counter(r[4] for r in self.rows)["missed"], 2)

    def test_own_takes_the_calls_only(self):
        """--own: the row of the old system's timer is not given, so the eat that cured it finds nothing."""
        alone = played(LOG, own=True)
        self.assertEqual(alone[1]["given"], 1)
        self.assertIn(("missed", "lobelia"), [(r[4], r[5]) for r in alone[2]])

    def test_calls_know_the_order_of_hit_and_cure(self):
        result = played(CALLS)
        self.assertEqual([c[1:] for c in result[4]], [["paralysis", 0.061, 1], ["paralysis", 0.201, 0]])
        self.assertEqual(result[1]["given"], 2)   # the third row is our own trigger's, 2 ms before: nobody calls that fast
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            tt.order([result])
        text = out.getvalue()
        self.assertRegex(text, r"0\.05 to 0\.10 s before the call: the hit in front of it\s+1 of\s+1")
        self.assertRegex(text, r"0\.20 to 0\.25 s before the call: the hit in front of it\s+0 of\s+1")

    def test_calls_take_the_newest_cure_and_one_hit_line(self):
        self.assertEqual([c[1:] for c in played(TWICE)[4]], [["paralysis", 0.051, 1]])

    def test_calls_need_a_hit_line_of_a_trigger(self):
        result = played(NO_LINE)
        self.assertEqual(result[1]["given"], 6)
        self.assertEqual(result[4], [])

    def test_errors_are_squares_and_each_fight_is_judged_by_the_others(self):
        """Fight A wants a limit over 0.3 s, fight B one under it: each is wrong once by the other's choice (2.0; by its own 1.0)."""
        calls = {"A": [["A", "x", .1, 1], ["A", "x", .3, 1]], "B": [["B", "x", .1, 1], ["B", "x", .3, 0]]}
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            tt.order([(log, {}, [], [], rows) for log, rows in calls.items()])
        text = out.getvalue()
        self.assertIn("always behind the cure 3.0, SHARE to 0 at 0.48 s 0.6", text)
        self.assertRegex(text, r"a fixed limit, chosen without .*: 2\.0")
        self.assertRegex(text, r"a share, chosen without .*: 1\.1")


if __name__ == "__main__":
    unittest.main()
