#!/usr/bin/env python3
"""Tests for tools/repeats.py: the record of repeat faults and its numbers (debate A FINAL 2026-12-16, sections 1-2).

    python -B tools/test_repeats.py

The record goes to a temp folder (LEVI_REPEATS), never into the real `.wades/repeats/`.
"""
import json
import os
import shutil
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import repeats as rp  # noqa: E402


class Record(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp(prefix="repeats-")
        self.addCleanup(shutil.rmtree, self.dir, True)
        self.old = os.environ.get("LEVI_REPEATS")
        os.environ["LEVI_REPEATS"] = self.dir
        self.addCleanup(self.restore)

    def restore(self):
        if self.old is None:
            os.environ.pop("LEVI_REPEATS", None)
        else:
            os.environ["LEVI_REPEATS"] = self.old

    def test_the_seed_is_the_13_events_of_2026_12_16_once(self):
        self.assertEqual(rp.seed(), 13)
        self.assertEqual(rp.seed(), 0, "the ids make a second run a no-op")
        rec = rp.load()
        nb = rp.numbers(rec, {"2026-12-16"})
        self.assertEqual(nb["counts"], {"A": 13, "R": 11, "B": 2})
        self.assertEqual((nb["A"], nb["N"]), (13.0, 4))
        self.assertEqual(nb["by_cause"], {"python-stdin": [6, 0], "unchecked-number": [3, 0], "doc-missing-file": [2, 0], "live-check-no-proof": [0, 2]})
        self.assertTrue(all(e["source"].startswith(".tmp/debates/facts.md line ") and e["observer"] for e in rec["event"]))

    def test_a_block_run_is_a_blocked_attempt_and_a_pass_is_not(self):
        rp.add_run("python-stdin", "pass", session="s1", when="2026-12-17T10:00:00")
        rp.add_run("python-stdin", "block", session="s1", when="2026-12-17T10:01:00")
        rp.add_event("python-stdin", "escaped", "the daily transcript scan", "a session without the hook", session="s2", when="2026-12-17T11:00:00")
        nb = rp.numbers(rp.load(), {"2026-12-17"})
        self.assertEqual(nb["counts"], {"A": 2, "R": 1, "B": 1})

    def test_lines_are_deduplicated_by_id_and_a_bad_line_is_counted(self):
        rp.add_event("doc-missing-file", "escaped", "o", "s", eid="e-1", session="a", when="2026-12-17T00:00:00")
        rp.add_event("doc-missing-file", "escaped", "o", "s", eid="e-1", session="b", when="2026-12-17T00:00:00")
        with open(os.path.join(self.dir, "b.jsonl"), "a", encoding="utf-8") as f:
            f.write("{not json\n")
        rec = rp.load()
        self.assertEqual((len(rec["event"]), rec["bad"]), (1, 1))

    def test_a_wrong_line_is_refused(self):
        with self.assertRaises(ValueError):
            rp.add_event("x", "maybe", "o", "s")
        with self.assertRaises(ValueError):
            rp.add_event("x", "escaped", "", "s")
        with self.assertRaises(ValueError):
            rp.add_run("x", "fine")

    def test_slices_of_7_active_days_and_the_new_causes(self):
        for d in range(17, 27):                                              # 10 active days
            rp.add_run("python-stdin", "pass", session="s", when="2026-12-%02dT09:00:00" % d)
        rp.add_event("new-cause", "escaped", "o", "s", when="2026-12-25T09:00:00")
        out = rp.report(rp.load(), since="2026-12-17")
        slices = [l for l in out if l.startswith("slice")]
        self.assertEqual(len(slices), 2)
        self.assertTrue(slices[0].startswith("slice 2026-12-17..2026-12-23 (7 active days)"), slices[0])
        self.assertIn("OPEN", slices[1])
        self.assertIn("N 1", slices[1])
        self.assertIn("C UNVERIFIED (no read)", slices[0])
        self.assertIn("UNVERIFIED (no line on that day", out[1], "no seed: the baseline is unverified, never 0")
        self.assertIn("M: UNVERIFIED", "\n".join(out))

    def test_corrections_count_only_when_calibrated_and_100_messages(self):
        days = {"2026-12-20"}
        rec = {"read": [{"time": "2026-12-20T09:00:00", "messages": 120, "corrections": 6, "repeat_corrections": 2, "calibration": "3/5"}]}
        self.assertIn("no calibrated read", rp.corrections(rec, days)["C"])
        rec["read"][0]["calibration"] = "4/5"
        self.assertEqual(rp.corrections(rec, days), {"C": 1.67, "T": 5.0, "messages": 120})
        rec["read"][0]["messages"] = 80
        self.assertIn("80 messages, 100 needed", rp.corrections(rec, days)["T"])

    def test_the_tags_of_a_report(self):
        good = rp.add_run("rederive", "pass", session="pm")
        bad = rp.add_run("rederive", "block", session="pm")
        other = rp.add_run("python-stdin", "pass", session="pm")
        text = "8,200 [checked: %s] and 15 [checked: %s] and 3 [checked: %s] and [checked: r-none]" % (good, bad, other)
        tags, missing = rp.check_tags(text, rp.load())
        self.assertEqual(len(tags), 4)
        self.assertEqual(missing, [bad, other, "r-none"])
        path = os.path.join(self.dir, "report.txt")
        with open(path, "w", encoding="utf-8") as f:
            f.write("8,200 [checked: %s]" % good)
        self.assertEqual(rp.main(["tags", path]), 0)
        with open(path, "w", encoding="utf-8") as f:
            f.write("8,200 [checked: r-none]")
        self.assertEqual(rp.main(["tags", path]), 1)

    def test_an_error_run_is_reported(self):
        rp.add_run("python-stdin", "error", session="s", detail="hook file missing")
        self.assertTrue(any("control errors: 1" in l for l in rp.report(rp.load())))

    def test_one_file_per_session(self):
        rp.add_run("c", "pass", session="abc/../x")
        rp.add_run("c", "pass", session="other")
        self.assertEqual(sorted(os.listdir(self.dir)), ["abc_.._x.jsonl", "other.jsonl"])
        with open(os.path.join(self.dir, "other.jsonl"), encoding="utf-8") as f:
            self.assertEqual(json.loads(f.readline())["kind"], "run")


if __name__ == "__main__":
    unittest.main()
