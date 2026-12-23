#!/usr/bin/env python3
"""Tests for tools/pvp_scorecard.py: the measure registry, each family of measures on small synthetic
logs, "not measured" in place of 0, the CSV (one row per fight) and the trend.

    python -B tools/test_pvp_scorecard.py
"""
import io
import os
import shutil
import sys
import tempfile
import unittest
from contextlib import redirect_stdout

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opponent_model as om  # noqa: E402
import pvp_scorecard as sc  # noqa: E402

LAYERS = om.Layers()
HEAD = ("# LEVI fight log | version 4.7.698 | started 2026-12-16 08:59:48 | opponent Bob | our class Apostate | "
        "attacked by Runewarden | rounds raw\n")
HEAD_MAGI = HEAD.replace("our class Apostate", "our class Magi")


def curse(t, c):
    return f"{t} | Summoning up the curse of {c}, you stare at Bob, giving him the evil eye."


def prompt(t, flags="cexkdb-", mana="High", health="Full"):
    return f"{t} P H: {health}, M: {mana}, E: Full, W: High {flags}"


LOG_NAME = "2026-12-16_090000_Bob.log"


def write_log(d, *rows, head=HEAD, stop="# stopped: we died | 10 rows | 10.0 s"):
    path = os.path.join(d, LOG_NAME)
    with open(path, "w", encoding="utf-8") as f:
        f.write(head + "\n".join(rows) + "\n" + stop + "\n")
    return path


def score(*rows, head=HEAD, stop="# stopped: we died | 10 rows | 10.0 s"):
    d = tempfile.mkdtemp(prefix="sc_log_")
    try:
        meta, r = sc.read_log(write_log(d, *rows, head=head, stop=stop))
        return sc.score_fight(meta, r, LAYERS)
    finally:
        shutil.rmtree(d)


# A small fight: our rounds every 2 s, his DSL packets, a shield, a parry, a rebound self-drop, a kena rune.
FIGHT = [
    prompt("09:00:00.000"),
    "09:00:00.100 | Bob slashes into you with a scimitar.",
    "09:00:00.100 | Health lost: 500 (physical cutting).",
    "09:00:00.100 | A prickly stinging overcomes your body, fading away into numbness.",
    "09:00:00.101 | As Bob carves into you, you perceive that he has dealt 8.0% damage to your head.",
    prompt("09:00:00.102"),
    curse("09:00:00.500", "asthma"), curse("09:00:00.500", "paralysis"),
    "09:00:00.500 | Your aura of weapons rebounding disappears.",
    "09:00:00.500 -def rebounding",
    prompt("09:00:00.501", flags="cekdb-"),
    "09:00:01.000 | Bob eats a magnesium chip.",
    "09:00:02.000 | Bob slashes into you with a scimitar.",
    "09:00:02.000 | Health lost: 400 (physical cutting).",
    prompt("09:00:02.001"),
    curse("09:00:02.500", "asthma"), curse("09:00:02.500", "weariness"),
    prompt("09:00:02.501", flags="cekdb-"),
    "09:00:03.000 +def shield",
    "09:00:03.000 | You touch the tattoo and a nearly invisible magical shield forms around you.",
    "09:00:03.000 | Equilibrium used: 3.40s.",
    prompt("09:00:03.001", flags="cxkdb-"),
    "09:00:04.000 | Bob razes your magical shield with a scimitar.",
    "09:00:04.000 | Bob slashes into you with a scimitar.",
    "09:00:04.000 | Health lost: 300 (physical cutting).",
    "09:00:04.000 -def shield",
    "09:00:04.001 | A duskflight falcon dives at you, raking your face with its talons.",
    "09:00:04.001 | Health lost: 100 (physical blunt).",
    prompt("09:00:04.002", mana="Low"),
    "09:00:04.500 | The kena rune flashes bright upon a scimitar in the hand of Bob.",
    "09:00:05.000 | You will now attempt to parry attacks to your head.",
    "09:00:05.100 > touch shield",
    "09:00:05.150 | You must be standing first.",
    "09:00:05.500 | You bleed 20 health.",
    "09:00:06.000 | Bob slashes into you with a scimitar.",
    "09:00:06.000 | You parry the attack with a deft manoeuvre.",
    prompt("09:00:06.001", mana="Low"),
    curse("09:00:06.500", "clumsy"), curse("09:00:06.500", "paralysis"),
    prompt("09:00:06.501", flags="cekdb-", mana="Low"),
    "09:00:08.000 | Bob slashes into you with a scimitar.",
    "09:00:08.000 | Health lost: 450 (physical cutting).",
    prompt("09:00:08.001", mana="Low"),
    curse("09:00:08.500", "clumsy"), curse("09:00:08.500", "stupid"),
    prompt("09:00:10.000", mana="Low"),
]


class Registry(unittest.TestCase):
    def test_every_measure_is_computed_and_every_value_registered(self):
        S = score(*FIGHT)
        self.assertEqual(set(S["v"]), set(sc.MEASURE_KEYS))

    def test_registry_rows_are_complete(self):
        for m in sc.MEASURES:
            for k in ("id", "name", "unit", "formula", "source", "added", "reason", "asked_by"):
                self.assertTrue(m.get(k), f"{m.get('id')} has no {k}")
        self.assertEqual(len(sc.MEASURE_KEYS), len(set(sc.MEASURE_KEYS)))
        for p in sc.PROPOSED:
            self.assertTrue(p["id"] and p["needs"] and p["reason"] and p["asked_by"] and p["added"])
            self.assertNotIn(p["id"], sc.MEASURE_KEYS)

    def test_measures_text_has_both_sections(self):
        t = sc.measures_text()
        self.assertIn("PROPOSED", t)
        self.assertIn("disfigure_cost_s", t)
        self.assertIn("wasted_ready", t)

    def test_tool_names_no_player(self):
        with open(sc.__file__, encoding="utf-8") as f:
            src = f.read()
        self.assertNotIn("Arcturus", src)


class Measures(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.S = score(*FIGHT)
        cls.v = cls.S["v"]

    def test_outcome_and_duration(self):
        self.assertEqual(self.v["outcome"], "loss")
        self.assertEqual(self.v["duration_s"], 10.0)

    def test_rounds_and_clock(self):
        # Rounds at 00.5, 02.5, 06.5, 08.5: gaps 2, 4, 2, median 2.0. He is in the room for all 10 s,
        # so 10 / 2.0 = 5 rounds were possible and we sent 4.
        self.assertEqual(self.v["rounds_sent"], 4)
        self.assertEqual(self.v["round_clock_s"], 2.0)
        self.assertEqual(self.v["rounds_possible"], 5.0)
        self.assertEqual(self.v["offense_uptime"], 0.8)

    def test_wasted_landings(self):
        # paralysis at 06.500 lands after the magnesium at 01.000 cured it: not wasted. asthma at 02.500 (never cured)
        # and clumsy at 08.500 (clumsy of 06.500 still on) are wasted.
        self.assertEqual(self.v["wasted_on"], 2)

    def test_ready_cure(self):
        # His only eat is at 01.000 and its window is the kb eat clock (1.507 s, he ate once). The two landings
        # at 02.500 fall inside it; every other landing meets an idle eat with no anorexia on him. Stupidity is
        # also FOCUS-curable, and FOCUS was idle with no impatience on him.
        got = [(x["aff"], x["ready"]) for x in self.S["landings"]]
        self.assertEqual(got, [("asthma", ["eat"]), ("paralysis", ["eat"]), ("asthma", []), ("weariness", []),
                               ("clumsiness", ["eat"]), ("paralysis", ["eat"]), ("clumsiness", ["eat"]),
                               ("stupidity", ["eat", "focus"])])
        self.assertEqual(self.v["wasted_ready"], 6)

    def test_window_after_his_eat(self):
        # asthma and weariness at 02.500: his eat at 01.000 is 1.5 s ago, inside his eat window (1.507 s): 2 in.
        # Eat is the only channel he used, so both are also in a full window. The other 6 are outside.
        w = [x for x in self.S["landings"] if x["aff"] == "weariness"][0]
        self.assertEqual(w["main"], "eat")
        self.assertEqual(self.v["in_window"], 2)
        self.assertEqual(self.v["in_full_window"], 2)
        self.assertEqual(self.v["out_window"], 6)

    def test_our_side(self):
        self.assertEqual(self.v["dmg_falcon"], 100)
        self.assertEqual(self.v["dmg_bleed"], 20)
        self.assertEqual(self.v["dmg_his"], 1650)
        self.assertIsNone(self.v["dmg_dealt"])            # never 0: not measured

    def test_shield_event(self):
        sh = [e for e in self.S["def_events"] if e["kind"] == "shield"]
        self.assertEqual(len(sh), 1)
        self.assertEqual(sh[0]["cost"], 3.4)
        self.assertEqual(sh[0]["denied"], 1)              # the raze
        self.assertIsNotNone(sh[0]["attack_shift"])
        self.assertGreater(sh[0]["offense_cost"], 0)      # balance came back inside the 3.4 s

    def test_parry_event_and_refusal(self):
        p = [e for e in self.S["def_events"] if e["kind"] == "parry"]
        self.assertEqual(p[0]["denied"], 1)
        self.assertEqual(self.v["def_refused"], 1)
        self.assertEqual(self.S["refused_def"][0]["cmd"], "touch shield")

    def test_tracker_rows_list_several_and_a_block_keeps_what_was_held(self):
        # 026 writes one +tar row per "tar afflicted" event, the event's list space-joined; a !tar row takes back the
        # blocked give, and an affliction held before that give stays (the third review, R3-4; the re-review N6).
        S = score(prompt("09:00:00.000"),
                  "09:00:00.100 +tar asthma", "09:00:00.200 +tar weariness",
                  "09:00:01.000 +tar asthma weariness paralysis", "09:00:01.010 !tar parry asthma weariness paralysis",
                  prompt("09:00:02.000"))
        self.assertEqual(S["tracker"].at(9 * 3600 + 0.5), frozenset({"asthma", "weariness"}))
        self.assertEqual(S["tracker"].at(9 * 3600 + 1.005), frozenset({"asthma", "weariness", "paralysis"}))
        self.assertEqual(S["tracker"].at(9 * 3600 + 1.5), frozenset({"asthma", "weariness"}))

    def test_a_row_naming_an_affliction_twice_is_one_give(self):
        # 017 appends one entry per call argument, so a duplicate in the call is a duplicate in the row (fourth review R4-2).
        S = score(prompt("09:00:00.000"),
                  "09:00:01.000 +tar paralysis paralysis", "09:00:01.010 !tar parry paralysis paralysis",
                  prompt("09:00:02.000"))
        self.assertEqual(S["tracker"].at(9 * 3600 + 1.5), frozenset())

    def test_rebounding_self_drop(self):
        self.assertEqual(self.v["reb_self_drops"], 1)
        self.assertGreater(self.v["reb_lost_s"], 9)        # never back up

    def test_kena_and_mana(self):
        self.assertEqual(self.v["kena_fires"], 1)
        self.assertGreater(self.v["mana_low_s"], 5)

    def test_not_measured_prints_never_zero(self):
        txt = sc.report(self.S)
        self.assertIn("dealt: not measured", txt)
        self.assertEqual(sc.fmt(None), sc.NM)
        self.assertEqual(sc.fmt(0), "0")

    def test_report_is_timeline_first_health_last(self):
        txt = sc.report(self.S)
        self.assertLess(txt.index("1. TIMING"), txt.index("9. DAMAGE"))
        self.assertLess(txt.index("3. DEFENSIVE"), txt.index("9. DAMAGE"))


class ParryAndPrep(unittest.TestCase):
    """The limb prep, parry, bypass and response measures (the maintainer, 2026-12-16)."""

    @staticmethod
    def jab(t, limb):
        return f"{t} | Lightning-quick, Bob jabs your {limb} with a scimitar."

    @staticmethod
    def perceive(t, limb):
        return f"{t} | As Bob carves into you, you perceive that he has dealt 7.9% damage to your {limb}."

    def fight(self):
        rows = ["09:00:00.000 +def parrying (head)", prompt("09:00:00.001")]
        # 12 landed head hits (6 swings of 2 blades) bring the head to one hit from break (002's formula)
        for i in range(6):
            t = f"09:00:{2 * i + 1:02d}.000"
            rows += [self.jab(t, "left leg"), self.perceive(t, "left leg"), self.jab(t, "left leg"), self.perceive(t, "left leg"),
                     prompt(f"09:00:{2 * i + 1:02d}.010")]
        rows += [self.jab("09:00:14.000", "head"), "09:00:14.000 | You parry the attack with a deft manoeuvre.", prompt("09:00:14.010"),
                 "09:00:15.000 +aff paralysis", self.jab("09:00:16.000", "head"), self.perceive("09:00:16.000", "head"), prompt("09:00:16.010"),
                 "09:00:17.000 +aff nausea",
                 "09:00:18.000 | Bob bats your weak attempt to defend against his attack aside.",
                 self.jab("09:00:18.000", "head"), self.perceive("09:00:18.000", "head"), prompt("09:00:18.010"),
                 "09:00:19.000 +aff damagedleftleg", prompt("09:00:20.000")]
        return score(*rows)

    def test_prep_timeline(self):
        v = self.fight()["v"]
        self.assertEqual(v["limb_hits"], 14)
        self.assertEqual(v["limb_hit_pct"], 7.9)
        self.assertEqual(v["prep_first_limb"], "left leg")
        self.assertEqual(v["prep_first_s"], 10.0)          # first hit 09:00:01, twelfth at 09:00:11
        self.assertEqual(v["prep_first_swings"], 6)
        self.assertEqual(v["prep_entries"], 1)
        self.assertEqual(v["limb_breaks"], 1)

    def test_parry_bypass_and_response(self):
        v = self.fight()["v"]
        self.assertEqual(v["parry_parried"], 1)
        self.assertAlmostEqual(v["parry_cover"], 3 / 15, places=3)
        self.assertAlmostEqual(v["parry_rate"], 1 / 3, places=3)
        self.assertEqual(v["parry_failed_para"], 1)        # the bypassed blade is not a failure
        self.assertEqual(v["parry_failed_other"], 0)
        self.assertEqual(v["bypass_lines"], 1)
        self.assertEqual(v["bypass_at_parry"], 1)
        self.assertEqual(v["bypass_nausea_share"], 1.0)
        self.assertEqual(v["parry_blocked_share"], round(2 / 9, 3))
        self.assertEqual(v["resp_parried_n"], 1)
        self.assertEqual(v["resp_parried_same"], 1.0)
        self.assertEqual(v["resp_hit_n"], 7)
        self.assertEqual(v["parry_leg_share"], 0.0)

    def test_no_aimed_blade_is_not_measured(self):
        v = score(prompt("09:00:00.000"), "09:00:01.000 | Bob slashes into you with a scimitar!", prompt("09:00:01.010"))["v"]
        for k in ("parry_rate", "parry_cover", "prep_first_s", "resp_parried_same", "bypass_nausea_share"):
            self.assertIsNone(v[k], k)


class Locks(unittest.TestCase):
    def test_lock_time_and_critical_point_on_us(self):
        S = score(prompt("09:00:00.000"),
                  "09:00:01.000 +aff asthma", "09:00:02.000 +aff slickness",      # one from softlock at 2.0
                  "09:00:03.000 +aff anorexia",                                     # softlock 3.0 .. 6.0
                  "09:00:06.000 -aff anorexia", prompt("09:00:10.000"))
        v = S["v"]
        self.assertEqual(v["our_softlock_s"], 3.0)
        # 2.0 one from softlock (reached at 3.0: converted), 3.0 one from hardlock (not reached), 6.0 one from
        # softlock again after the anorexia cure (not reached).
        self.assertEqual(v["crit_ours"], 3)
        self.assertEqual(v["crit_ours_done"], 1)

    def test_no_opponent_row_is_not_measured(self):
        # A header and our own prompts, but no row names him: nothing of his was parsed.
        S = score(prompt("09:00:00.000"), "09:00:01.000 | You bleed 20 health.", prompt("09:00:02.000"))
        v = S["v"]
        for k in ("dmg_his", "dmg_falcon", "dmg_other_creature", "dmg_bleed", "dmg_unattributed", "reb_self_drops",
                  "reb_lost_s", "reb_razes", "reb_rebounds", "falcon_dmg_per_min", "falcon_lines_per_min",
                  "def_denied_blades", "his_attack_gap_s"):
            self.assertIsNone(v[k], k)
        txt = sc.report(S)
        self.assertNotIn("his blades 0", txt)
        self.assertNotIn("0 times", txt)
        self.assertIn("REBOUND HOLD (MODEL; HOLD_WINDOW 1.0 s from 006_Rebound_Hold.lua, off in this fight):\n     not measured", txt)

    def test_no_delivery_is_not_measured(self):
        S = score(prompt("09:00:00.000"), "09:00:05.000 | Bob slashes into you with a scimitar.", prompt("09:00:06.000"),
                  head=HEAD_MAGI)
        self.assertIsNone(S["v"]["offense_uptime"])
        self.assertIsNone(S["v"]["rounds_sent"])
        self.assertIn("not measured", sc.report(S))


class Steps(unittest.TestCase):
    def test_time_where_and_entries(self):
        s = sc.Steps(0)
        s.set(1.0, 2)
        s.set(3.0, 0)
        self.assertEqual(s.time_where(0, 5, lambda x: x == 2), 2.0)
        self.assertEqual(s.entries(lambda x: x == 2), [1.0])
        self.assertEqual(s.at(2.0), 2)


class CsvAndTrend(unittest.TestCase):
    def test_one_row_per_fight_and_trend(self):
        S = score(*FIGHT)
        d = tempfile.mkdtemp(prefix="sc_csv_")
        path = os.path.join(d, "sub", "scorecard.csv")
        try:
            self.assertEqual(sc.update_csv([S], path), 1)
            self.assertEqual(sc.update_csv([S], path), 1)            # scored again: replaced, not added
            rows = sc.read_csv(path)
            row = rows[LOG_NAME]
            self.assertEqual(row["dmg_dealt"], sc.NM)
            self.assertEqual(row["outcome"], "loss")
            t = sc.trend_text(path)
            self.assertIn("By our class", t)
            self.assertIn("Apostate", t)
        finally:
            for root, dirs, files in os.walk(d, topdown=False):
                for f in files:
                    os.remove(os.path.join(root, f))
                for x in dirs:
                    os.rmdir(os.path.join(root, x))
            os.rmdir(d)

    def test_bare_csv_name(self):
        S = score(*FIGHT)
        d, here = tempfile.mkdtemp(prefix="sc_bare_"), os.getcwd()
        try:
            os.chdir(d)
            self.assertEqual(sc.update_csv([S], "bare.csv"), 1)
            self.assertTrue(os.path.exists(os.path.join(d, "bare.csv")))
        finally:
            os.chdir(here)
            shutil.rmtree(d)

    def test_trend_reads_an_older_csv(self):
        d = tempfile.mkdtemp(prefix="sc_old_")
        try:
            path = os.path.join(d, "old.csv")
            with open(path, "w", encoding="utf-8", newline="") as f:
                f.write("log,opponent,our_class\nx.log,Bob,Apostate\n")         # no outcome, no duration, no measures
            t = sc.trend_text(path)
            self.assertIn("Apostate", t)
        finally:
            shutil.rmtree(d)

    def test_append_with_every_log_skipped_fails(self):
        d = tempfile.mkdtemp(prefix="sc_skip_")
        try:
            empty, missing = os.path.join(d, "empty.log"), os.path.join(d, "missing.log")
            with open(empty, "w", encoding="utf-8") as f:
                f.write("# nothing\n")
            buf, err = io.StringIO(), io.StringIO()
            from contextlib import redirect_stderr
            with redirect_stdout(buf), redirect_stderr(err):
                rc = sc.main([empty, missing, "--append", "--csv", os.path.join(d, "s.csv")])
            self.assertNotEqual(rc, 0)
            self.assertIn("no fight", (buf.getvalue() + err.getvalue()).lower())
            self.assertFalse(os.path.exists(os.path.join(d, "s.csv")))
        finally:
            shutil.rmtree(d)

    def test_default_data_dir_needs_its_drive(self):
        self.assertIsNone(sc.default_csv_error("D:/LEVI-Data/.pvp", exists=lambda p: True))
        msg = sc.default_csv_error("D:/LEVI-Data/.pvp", exists=lambda p: False)
        self.assertIn("LEVI_PVP_DIR", msg)

    def test_cli_measures(self):
        buf = io.StringIO()
        with redirect_stdout(buf):
            rc = sc.main(["--measures"])
        self.assertEqual(rc, 0)
        self.assertIn("PROPOSED", buf.getvalue())


if __name__ == "__main__":
    unittest.main(verbosity=1)
