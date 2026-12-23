#!/usr/bin/env python3
"""Tests for the DEFEND / LEAVE advisor against the data it copies and our filed fights (tools/fight_state_replay.py
runs the shipped Lua, misc_scripts/054 and 055).

    python -B tools/test_fight_state_replay.py

Exit status: 0 = passed, 1 = a failure, 2 = NOT RUN (no lupa).
"""
import json
import os
import re
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import fight_state_replay as fs  # noqa: E402

OURS = "kb/raw/logs/ours/"
TRIGGERS = None


def setUpModule():
    """Also for `python -m unittest`: without it every replay ended in a NameError."""
    global TRIGGERS
    if fs.lupa is None:
        raise unittest.SkipTest("no lupa with Lua 5.1")
    os.chdir(ROOT)
    TRIGGERS = fs.trigger_files()


def rows(name, *states):
    d = fs.table(os.path.join(ROOT, OURS + name), False, TRIGGERS)
    assert not d["errors"], d["errors"]
    return [r for r in d["rows"] if not states or r["state"] in states], d


class Data(unittest.TestCase):
    """The two tables of 054 are copies; the kb files are the home."""

    def setUp(self):
        self.F = fs.Replay("Serpent", "Bob", triggers=[]).g.ataxiaFightState

    def test_pursuit_rows(self):
        with open(os.path.join(ROOT, "kb", "classes", "pursuit.json"), encoding="utf-8") as f:
            kb = json.load(f)["rows"]
        def names(rows):
            return sorted(a.split(" (")[0] for a in rows)
        lua = {k: (v.foot, v.grade, bool(v.early), sorted(v.grounds.values()), sorted(v.groundsIf.values()) if v.groundsIf else [])
               for k, v in self.F.CLASS.items()}
        want = {k: (v["foot"], v["grade"], v.get("early", False), names(v["grounds"]), names(v.get("groundsIf", []))) for k, v in kb.items()}
        self.assertEqual(lua, want)

    def test_pursuit_sources_exist(self):
        with open(os.path.join(ROOT, "kb", "classes", "pursuit.json"), encoding="utf-8") as f:
            kb = json.load(f)["rows"]
        for cls, row in kb.items():
            self.assertIn(row["foot"], ("pays", "followed", "strike"), cls)
            for a in row["follows"] + row["hinders"] + row["grounds"] + row.get("groundsIf", []):
                m = re.search(r"\((\w+_\d+)\)$", a)
                self.assertTrue(m and os.path.exists(os.path.join(ROOT, "kb", "raw", "abadmin", m.group(1) + ".txt")), (cls, a))

    def test_kill_limbs(self):
        with open(os.path.join(ROOT, "kb", "classes", "kill-limbs.json"), encoding="utf-8") as f:
            kb = json.load(f)["rows"]
        want = {}
        for key, kills in kb.items():
            got = [sorted((limb, (k["levels"][i] if i < len(k["levels"]) else None) or 2) for i, step in enumerate(k["steps"]) for limb in step)
                   for k in kills if k["steps"] and not k.get("parry_only")]
            if got:
                want[key] = got
        lua = {k: [sorted((x[1], x[2]) for x in r.limbs.values()) for r in v.values()] for k, v in self.F.KILLS.items()}
        self.assertEqual(lua, want)


class OurFights(unittest.TestCase):
    """OURS, through the replay's health model. The numbers are what the rule gave on 2026-12-18."""

    def test_alchemist_truelock_leave_before_the_inundate(self):
        got, d = rows("2026-12-17_194826_Arcturus.log", "LEAVE")
        # INUNDATE 2 came at 140.42 s of the log (the fight page), the death at 156.75. The call at phlegmatic 5 comes while
        # the way is open; the alarm box of 102.1 s came under a paralysis.
        early = [r for r in got if "INUNDATE" in r["why"] and r["t"] < 102 and r["death"] and not r["held"]]
        self.assertTrue(early)
        self.assertIn("EVADE", early[0]["move"])
        self.assertTrue([r for r in got if 102 < r["t"] < 140.42 - 10])
        self.assertLessEqual(len(got), 8)

    def test_no_ready_just_before_a_leave_and_no_box_on_a_box(self):
        """The PM's tuning of 2026-12-18. The second box inside 10 s is only for a kill that is ready."""
        got, d = rows("2026-12-17_194826_Arcturus.log")
        for r in got:
            if r["state"] == "READY":
                self.assertEqual([x["t"] for x in got if x["state"] == "LEAVE" and 0 <= x["t"] - r["t"] < 8], [])
        got, d = rows("2026-12-16_085948_Arcturus.log", "LEAVE")
        self.assertEqual([r["box"] for r in got if 518 < r["t"] < 519], [True, False])

    def test_psion_is_defend_one_level_before_the_alarm(self):
        got, d = rows("2026-12-17_200723_Veera.log")
        self.assertEqual([r["state"] for r in got if r["state"] == "LEAVE"], [])
        self.assertEqual(got[0]["state"], "DEFEND")
        self.assertGreater(got[0]["death"], 30)

    def test_raid_death_is_called_while_the_way_is_open(self):
        got, d = rows("2026-12-02_105932_Aegoth.log", "LEAVE")
        self.assertEqual(len(got), 1)
        self.assertIsNone(got[0]["held"])
        self.assertGreater(got[0]["death"], 5)

    def test_quiet_where_nothing_was_near(self):
        got, d = rows("2026-12-17_161653_Antoninus.log")
        self.assertEqual(got, [])

    def test_defend_speaks_again(self):
        """Veera 2 was silent from 55 s to the death at 87 s, Veera 1 at the truelock of 281.6 s."""
        got, d = rows("2026-12-17_200723_Veera.log", "DEFEND")
        self.assertTrue([r for r in got if 56 < r["t"] < 80])
        got, d = rows("2026-12-17_195720_Veera.log", "DEFEND")
        self.assertTrue([r for r in got if 281 < r["t"] < 284 and "TRUELOCKED" in r["why"]])

    def test_no_box_for_a_route_to_a_lock_or_a_slow_fall(self):
        """2026-12-16 Arcturus: the Head route at 46.1 and 72.4 s, and 47% health at 3% a second at 311.6 s."""
        got, d = rows("2026-12-16_085948_Arcturus.log", "LEAVE")
        self.assertEqual([r["t"] for r in got if r["t"] < 80 or 300 < r["t"] < 320], [])

    def test_a_heavy_blow_is_called_in_the_second_veera_fight(self):
        """2026-12-18: 27% of max health inside 3 s at 82.7 s, 4.7 s before the death; the 8 s rate alone said nothing until 85.2 s."""
        got, d = rows("2026-12-17_200723_Veera.log", "DEFEND")
        self.assertTrue([r for r in got if 82 < r["t"] < 84 and "a blow of" in r["why"] and r["death"] > 4])
        got, d = rows("2026-12-17_200723_Veera.log", "LEAVE")
        self.assertEqual(got, [])

    def test_the_gate_stays_open_while_he_hits_us(self):
        """Trigger 032 knows the knight's blows on no named limb, and `Health lost` holds a danger open."""
        got, d = rows("2026-12-16_085948_Arcturus.log", "LEAVE")
        self.assertGreater(d["fought"], 450)  # 370 s of the 532 s before
        self.assertLess(got[-1]["death"], 10)


if __name__ == "__main__":
    if fs.lupa is None:
        print("NOT RUN: test_fight_state_replay needs lupa with Lua 5.1 (C:/Python314/python has it)")
        sys.exit(2)
    unittest.main()
