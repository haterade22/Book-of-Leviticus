"""Tests for tools/mob_db.py: who owns a damage row, what an affliction proves, the interval, the fit, the store and the gate of the package's table.

The lines are real: kb/raw/live/2026-12-15_lesser_water_elementals.txt (an excerpt of our raw wade record; the expected values are counted by hand in it)
and the lines of kb/raw/live named at each test. The numbers of the fit tests are made, because the answer must be known.

    python -B tools/test_mob_db.py
"""
import contextlib
import io
import json
import os
import shutil
import sqlite3
import sys
import tempfile
import time
import unittest
from unittest import mock

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
os.environ["LEVI_WADE_SHARED"] = os.path.join(tempfile.gettempdir(), "no-shared-records-lv")     # wade_raw.shared_folder: never the real one
import mob_db as M  # noqa: E402
import wade_report  # noqa: E402

WATER = os.path.join(ROOT, "kb", "raw", "live", "2026-12-15_lesser_water_elementals.txt")
HEAD = "# LEVI wade record | version 4.7.686 | started 2026-12-15 10:06:00 | epoch %.3f | our class Runewarden | part 1 | wade started | rounds raw"
EPOCH = time.mktime((2026, 12, 15, 10, 6, 0, 0, 0, -1))
WAVE = "A lesser water elemental rears up and crashes down on itself like a roiling tide, sending a wave of freezing spray in all directions."
LUNGE = "A lesser water elemental lunges forward, enveloping you in its watery form and forcing water into your lungs."
SURGE = "A powerful surge of water erupts from a lesser water elemental, brutally battering your head and torso."


def water_lines():
    with open(WATER, encoding="utf-8") as f:
        return f.read().split("\n")[3:]


def record(path, body):
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(HEAD % EPOCH + "\n" + "\n".join(body) + "\n")


def own(texts, names=("lesser water elemental",), here=(), pets=()):
    return M.block_attacks([(float(i), t) for i, t in enumerate(texts)], M.Names(names, pets), here)


class Owner(unittest.TestCase):
    def test_the_wave_never_says_you_and_is_its_attack(self):
        got, other = own([WAVE, "Health lost: 3920 (cold)."])
        self.assertEqual([(a["name"], a["dmg"]) for a in got], [("lesser water elemental", [(3920, "cold")])])
        self.assertEqual(other, [])

    def test_our_own_lines_between_do_not_take_the_damage(self):
        got, other = own(["You slice into a lesser water elemental with a longsword.", "Damage dealt: 1007 (physical cutting).", "Health lost: 25 (raw)."])
        self.assertEqual(got, [])
        self.assertEqual([o[:3] for o in other], [("bleeding", 25, "raw")])

    def test_damage_after_our_own_damage_is_nobodys(self):
        got, other = own([SURGE, "Damage dealt: 1007 (physical cutting).", "Health lost: 400 (psychic)."])
        self.assertEqual([a["dmg"] for a in got], [[]])
        self.assertEqual(other[0][0], "unnamed")

    def test_the_burning_ground_is_not_the_denizen(self):
        got, other = own(["The roaring inferno engulfs you as you fight to find a way out.", "Health lost: 555 (fire)."], here=("lesser water elemental",))
        self.assertEqual(got, [])
        self.assertEqual(other[0][:3], ("burning ground", 555, "fire"))

    def test_the_ceiling_between_the_two_parts_of_one_attack(self):
        # kb/raw/live/fire_elementals_kite_death_2026-12-04.txt, rows 154 to 159
        ash = "As a lesser fire elemental flares brightly, the area is blanketed with a thick cloud of ash and smoke, making it hard to breathe and causing your eyes to water."
        got, other = own([ash, "Health lost: 826 (fire).", "The earth heaves, violently launching you skyward where your head collides painfully with the ceiling.",
                          "Health lost: 265 (physical blunt).", "The massive trauma to your head has damaged your skull and brain considerably.",
                          "Health lost: 2059 (asphyxiation)."], names=("lesser fire elemental",))
        self.assertEqual([a["dmg"] for a in got], [[(826, "fire"), (2059, "asphyxiation")]])
        self.assertEqual(other[0][:3], ("ceiling of the affix Claustrophobic", 265, "physical blunt"))

    def test_a_second_part_with_a_line_that_names_nobody(self):
        got, _ = own(["Swinging his hellforged sword, a crimson-skinned daemon slices into your shoulder with ease.", "Health lost: 879 (physical cutting).",
                      "You contract a plague most vile.", "Your thoughts cloud as a strange sense of displacement overcomes you.",
                      "Health lost: 716 (physical cutting)."], names=("crimson-skinned daemon",))
        self.assertEqual([a["dmg"] for a in got], [[(879, "physical cutting"), (716, "physical cutting")]])

    def test_a_line_that_begins_with_you_feel_is_its_attack_only_right_before_the_damage(self):
        gaze = "You feel yourself sinking into the black, endless pits of a disfigured ghost's eyeless sockets, momentarily reliving its death."
        got, _ = own([gaze, "Health lost: 1080 (psychic)."], names=("disfigured ghost",))
        self.assertEqual([a["dmg"] for a in got], [[(1080, "psychic")]])

    def test_another_name_for_it_by_the_last_word_when_one_name_has_it(self):
        bite = ["Leaping from the school, a vicious piranha sinks its teeth into your flesh.", "Health lost: 685 (physical cutting)."]
        got, _ = own(bite, names=(), here=("school of bloodthirsty piranha",))
        self.assertEqual(got[0]["name"], "school of bloodthirsty piranha")
        got, other = own(bite, names=(), here=("school of bloodthirsty piranha", "giant piranha"))
        self.assertEqual((got, other[0][0]), ([], "unnamed"))

    def test_a_hazard_with_a_line_between_it_and_the_damage(self):
        got, other = own([LUNGE, "Health lost: 1455 (asphyxiation).", "A bolt of incandescent lightning spears down from above, striking you in the chest.",
                          "Your muscles seize up.", "Health lost: 475 (electricity)."])
        self.assertEqual([a["dmg"] for a in got], [[(1455, "asphyxiation")]])
        self.assertEqual(other[0][:3], ("lightning of the affix Agoraphobic", 475, "electricity"))

    def test_an_arrival_a_shield_and_the_room_are_no_attack(self):
        for line in ("Like a molten tide, an unbound magma elemental flows in from the south.", "A nearly invisible magical shield forms around an unbound magma elemental.",
                     "The area is ablaze! An unbound magma elemental is here, tending its wounds."):
            got, other = own([line, "Health lost: 400 (fire)."], names=("unbound magma elemental",))
            self.assertEqual((got, other[0][0]), ([], "unnamed"), line)

    def test_our_own_falcon(self):
        got, other = own(["A razor-beaked falcon dives at you, raking your face with its talons.", "Health lost: 37 (physical cutting)."], pets=("falcon",))
        self.assertEqual((got, other[0][0]), ([], "our pet"))


SHADOW = "Your own shadow betrays you, leaving your thoughts scattered and wan."


class Affs(unittest.TestCase):
    """The maintainer, 2026-12-15: "You need to also account for the wade ongoing effects because they denizens may just be afflicting us due to those"."""

    def block(self, texts, gained, fx=(), names=("lesser water elemental", "lesser fire elemental")):
        s = M.Source()
        about = {"ripple": 30, "level": 230, "speed": 6, "fx": sorted(fx) if fx is not None else None, "maxhp": 12000}
        s.block(1.0, [(1.0, t) for t in texts], gained, M.Names(names), (), about)
        return s

    def rows(self, n, aff, given, fx=(), marks=()):
        return [{"affs": [aff] if i < given else [], "fx": list(fx) if fx is not None else None, "marks": list(marks)} for i in range(n)]

    def test_one_attacker_gives_them(self):
        s = self.block([SURGE, "Health lost: 892 (physical blunt)."], {"epilepsy", "confusion"})
        self.assertEqual((s.attacks[0]["affs"], s.loose), (["confusion", "epilepsy"], []))

    def test_two_denizens_in_one_block_prove_nothing(self):
        roar = "Maw agape, a lesser fire elemental lets out a fierce roar, sending a scorching gout of fire and magma to sear your flesh."
        s = self.block([SURGE, "Health lost: 892 (physical blunt).", roar, "Health lost: 900 (fire)."], {"epilepsy"})
        self.assertEqual([a.get("affs") for a in s.attacks], [None, None])
        self.assertEqual([(x["aff"], x["why"]) for x in s.loose], [("epilepsy", "two attackers")])
        s = self.block([SURGE, "Health lost: 892 (physical blunt).", "A lesser fire elemental stares at you."], {"epilepsy"})
        self.assertEqual([a.get("affs") for a in s.attacks], [None, None], "one of the two did no damage")

    def test_an_affliction_with_no_denizens_line_is_never_the_denizens(self):
        s = self.block(["The roaring inferno engulfs you as you fight to find a way out.", "Health lost: 555 (fire)."], {"burning"}, {"Blazing"})
        self.assertEqual((s.attacks, s.loose[0]["aff"], s.loose[0]["marks"], s.hazards[0]["kind"]), ([], "burning", ["Blazing"], "burning ground"))

    def test_an_immunity_that_stopped_it_counts_as_given(self):
        s = self.block([SURGE, "Health lost: 892 (physical blunt).", "Your immunity shields you from confusion."], set())
        self.assertEqual(s.attacks[0]["affs"], ["confusion"])

    def test_the_effects_line_decides_in_its_ripple(self):
        s = self.block([SURGE, "Health lost: 892 (physical blunt).", SHADOW], {"depression", "epilepsy"}, {"Meldscorned"})
        a = s.attacks[0]
        self.assertEqual((a["marks"], M.proof(a, "depression"), M.proof(a, "epilepsy")), (["Meldscorned"], "effect", "clean"))
        quiet = self.block([SURGE, "Health lost: 892 (physical blunt)."], {"depression"}, {"Meldscorned"}).attacks[0]
        self.assertEqual(M.proof(quiet, "depression"), "clean", "the effect is on, but its line is not here: it did not fire")

    def test_an_effect_with_no_known_line_can_always_be_the_giver(self):
        self.assertEqual(M.proof({"fx": ["Tundral"], "marks": []}, "shivering"), "effect")
        self.assertEqual(M.proof({"fx": None, "marks": []}, "shivering"), "unknown")

    def test_a_boon_with_a_price(self):
        self.assertEqual(M.proof({"fx": [], "marks": []}, "nausea", {"nausea"}), "effect")

    def test_own_from_the_effect_not_known_rare(self):
        with_it = self.rows(10, "depression", 8, ["Meldscorned"], ["Meldscorned"])
        says = lambda rows, aff="depression": M.verdicts(rows)[aff]["says"]
        self.assertEqual(says(self.rows(10, "epilepsy", 6), "epilepsy"), "own")
        self.assertEqual(says(with_it + self.rows(20, "depression", 0)), "effect")
        self.assertEqual(says(with_it), "not known")
        self.assertEqual(says(with_it + self.rows(20, "depression", 8)), "own")
        self.assertEqual(says(self.rows(40, "depression", 3)), "rare")
        self.assertEqual(M.verdicts(with_it + self.rows(20, "depression", 8))["depression"]["clean"], [8, 20])


class Raw(unittest.TestCase):
    """The excerpt of 2026-12-15, whole: one elemental in the room, 5 surges, 4 lunges, 1 wave."""

    def setUp(self):
        self.dir = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.dir)
        self.path = os.path.join(self.dir, "2026-12-15_094026_Runewarden.log")
        record(self.path, water_lines())
        self.got = M.read_raw(self.path, M.Names((), ("falcon",)), {36: 280})
        self.attacks = self.got.attacks

    def test_the_attacks_and_their_damage(self):
        got = {}
        for a in self.attacks:
            got.setdefault(M.signature(a["text"], a["name"])[:25], []).append(sum(d for d, _ in a["dmg"]))
        self.assertEqual(got, {"a powerful surge of water": [892, 962, 901, 873, 906], "<d> lunges forward, envel": [1455, 1398, 1685, 1430],
                               "<d> rears up and crashes ": [3920]})
        self.assertEqual({a["name"] for a in self.attacks}, {"lesser water elemental"})

    def test_level_speed_count_and_id(self):
        self.assertEqual({(a["ripple"], a["level"], a["speed"], a["alive"], a["who"]) for a in self.attacks}, {(36, 280, 7, 1, "337411")})

    def test_the_afflictions_of_each_attack(self):
        by = {}
        for a in self.attacks:
            by.setdefault(a["text"], []).append(a.get("affs"))
        self.assertEqual(by[SURGE], [["amnesia", "confusion", "epilepsy"]] * 5)
        self.assertEqual(by[LUNGE], [["asthma"]] * 4)
        self.assertEqual(by[WAVE], [["shivering"]])
        wave = next(a for a in self.attacks if a["text"] == WAVE)
        self.assertEqual(wave["fx"], ["Blazing", "Deluge", "Tundral"])
        self.assertEqual(M.verdicts([wave] * 3)["shivering"]["says"], "not known", "Tundral is on, and nobody saw the wave without it")
        self.assertEqual(M.verdicts([a for a in self.attacks if a["text"] == LUNGE])["asthma"]["says"], "own")

    def test_the_interval_is_two_seconds(self):
        every, n, how = M.intervals([("r", a["t"], a["alive"]) for a in self.attacks])
        self.assertEqual((every, n, how), (2.0, 9, "alone"))

    def test_the_ground_and_the_bleeding_are_kept_apart(self):
        ground = [h["amount"] for h in self.got.hazards if h["kind"] == "burning ground"]
        self.assertEqual((ground, sum(h["kind"] == "bleeding" for h in self.got.hazards)), ([555, 555, 555, 555], 4))
        self.assertEqual([x["aff"] for x in self.got.loose], ["burning", "burning"], "with the inferno, and no denizen's line")

    def test_the_wave_is_for_the_whole_room_and_the_lunge_is_not(self):
        self.assertEqual([M.room_wide(t, "lesser water elemental") for t in (WAVE, LUNGE, SURGE)], ["words", None, None])
        strum = "Leaping back and turning her attention to her instrument, a soldier of Osterrych strums an enchantingly foreign melody."
        self.assertEqual(M.room_wide(strum, "soldier of osterrych"), "not at us")


class Parts(unittest.TestCase):
    def read(self, body, fx):
        d = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, d)
        p = os.path.join(d, "2026-12-15_094026_Runewarden_part2.log")
        record(p, body)
        return M.read_raw(p, M.Names({"lesser water elemental"}), {}, fx).attacks

    def test_a_part_knows_its_ripple_from_the_state_row_and_its_effects_from_the_wade_log(self):
        body = ['10:06:00.000 # state {"basher":true,"inside":true,"ripple":36,"target":1}', "10:06:01.000 | " + SURGE, "10:06:01.001 | Health lost: 892 (physical blunt).", "10:06:01.002 P x"]
        a = self.read(body, lambda ripple: ["Deluge", "Tundral"] if ripple == 36 else None)[0]
        self.assertEqual((a["ripple"], a["level"], a["speed"], a["fx"]), (36, 280, 7, ["Deluge", "Tundral"]))

    def test_a_part_that_ends_inside_a_block_keeps_its_last_blow(self):
        body = ["10:06:01.000 | " + SURGE, "10:06:01.001 | Health lost: 892 (physical blunt)."]
        self.assertEqual([a["dmg"] for a in self.read(body, lambda ripple: None)], [[(892, "physical blunt")]])


class Traits(unittest.TestCase):
    ITEM = '{"attrib":"m","icon":"magical","id":"7","name":"a lesser water elemental"}'

    def read(self, rows, affix=None):
        d = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, d)
        p = os.path.join(d, "2026-12-15_100600_Magi.log")
        head = ["10:06:01.000 | You wade 36 ripples deep into the tides of memory:", "10:06:01.000 | Ongoing effects:", "10:06:01.000 | -----"]
        head += (["10:06:01.000 | %s:    The text." % affix] if affix else []) + ["10:06:01.000 | -----", "10:06:01.000 | Objective:      defeat 1 waves"]
        record(p, head + ["10:06:01.001 P x", "10:06:02.000 I list [%s]" % self.ITEM, '10:06:02.000 R {"num":1}', "10:06:02.001 P x"] + rows)
        got = M.read_raw(p, M.Names(()), {}).traits
        self.fx = {k[2] for k in got}
        return {k: sum((x[k] for x in got.values()), [] if k == "delay" else 0) for k in next(iter(got.values()))}

    HIT = ["10:06:03.000 | " + SURGE, "10:06:03.001 | Health lost: 892 (physical blunt).", "10:06:03.002 P x"]
    LEAVE = ["10:06:05.000 I list {}", '10:06:05.000 R {"num":2}', "10:06:05.001 P x"]
    COMES = ["10:06:08.000 I add " + ITEM, "10:06:08.001 P x"]

    def test_it_came_after_us(self):
        x = self.read(self.HIT + self.LEAVE + self.COMES)
        self.assertEqual((x["left"], x["followed"], x["delay"]), (1, 1, [3.0]))

    def test_it_stayed(self):
        x = self.read(self.HIT + self.LEAVE)
        self.assertEqual((x["left"], x["followed"]), (1, 0))

    def test_the_effects_of_the_ripple_are_on_the_row(self):
        self.read(self.HIT + self.LEAVE + self.COMES, "Prey")
        self.assertEqual(self.fx, {("Prey",)})
        self.read(self.HIT)
        self.assertEqual(self.fx, {()}, "Objective is a row of WADE STATUS and no effect")

    def test_health_back_in_the_fight_and_after_we_stepped_out(self):
        t = lambda at, hp: ['10:06:%s T {"hpperc":"%d%%","id":"7"}' % (at, hp), "10:06:%s P x" % at]
        x = self.read(t("03.000", 50) + t("04.000", 60) + self.LEAVE + ["10:06:06.000 I list [%s]" % self.ITEM, '10:06:06.000 R {"num":1}', "10:06:06.001 P x"]
                      + t("07.000", 100))
        self.assertEqual((x["targets"], x["heals"], x["away"], x["heal_max"]), (1, 1, 1, 40))


class Death(unittest.TestCase):
    def test_the_blow_that_killed_us_is_no_measurement(self):
        d = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, d)
        p = os.path.join(d, "x.txt")
        with open(p, "w", encoding="utf-8") as f:
            f.write("\n".join(["10:06:29.888 " + WAVE, "10:06:29.889 Health lost: 3920 (cold).", "10:06:29.889 10:06:29:889 [8520] [100] |(337411|33%)|[ [ shiv ]]  ",
                               "10:06:31.888 " + WAVE, "10:06:31.889 Health lost: 624 (cold).", "10:06:31.890 You have been slain by a lesser water elemental."]))
        attacks = M.read_death(p, M.Names({"lesser water elemental"}), 36, 280, {"shiv": "shivering"}, fx={"Tundral"}).attacks
        self.assertEqual(attacks[0]["fx"], ["Tundral"])
        self.assertEqual([(a["dmg"], a["last"]) for a in attacks], [([(3920, "cold")], 0), ([(624, "cold")], 1)])

    def test_the_log_of_the_second_death_also_holds_the_first(self):
        d = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, d)
        p = os.path.join(d, "x.txt")
        with open(p, "w", encoding="utf-8") as f:
            f.write("\n".join(["10:00:01.000 " + WAVE, "10:00:01.001 Health lost: 3755 (cold).", "10:00:01.002 You have been slain by a lesser water elemental.",
                               "10:06:29.888 " + WAVE, "10:06:29.889 Health lost: 3920 (cold).", "10:06:29.890 10:06:29:889 [8520] [100] |(337411|33%)|[ [ shiv ]]  ",
                               "10:06:31.890 You have been slain by a lesser water elemental."]))
        self.assertEqual([a["dmg"] for a in M.read_death(p, M.Names({"lesser water elemental"}), 36, 280, {}).attacks], [[(3920, "cold")]])

    def test_the_prompt_names_come_from_the_client(self):
        short = M.short_affs()
        self.assertEqual((short["epi"], short["AST"], short["shiv"]), ("epilepsy", "asthma", "shivering"))
        self.assertNotIn("la1", short, "it stands for two afflictions")


class Interval(unittest.TestCase):
    def test_two_in_the_room_each_every_two_seconds(self):
        rows = sorted([("r", 2.0 * i, 2) for i in range(12)] + [("r", 2.0 * i + 0.5, 2) for i in range(12)])
        self.assertEqual(M.intervals(rows)[0::2], (2.0, "several"))

    def test_too_few_is_an_answer(self):
        self.assertEqual(M.intervals([("r", 0.0, 1), ("r", 2.0, 1)]), (None, 1, None))

    def test_a_walk_to_the_next_one_is_no_rhythm(self):
        rows = [("r", 10.0 * i + d, 1, 6, "id%d" % i) for i in range(8) for d in (0, 2)]
        self.assertEqual(M.intervals(rows), (2.0, 8, "alone"))

    def test_two_that_attack_in_the_same_packet(self):
        rows = [("r", 2.0 * i + d, 2, 6, None) for i in range(12) for d in (0, 0.002)]
        self.assertEqual(M.intervals(rows)[0::2], (2.0, "several"))

    def test_no_interval_when_nobody_counted_the_room(self):
        self.assertEqual(M.intervals([("r", 2.0 * i, None) for i in range(20)]), (None, 0, None))

    def test_the_rhythm_goes_in_steps_with_the_speed(self):
        step = {6: 2.0, 7: 2.0, 8: 1.5}
        rows = {"d%d" % d: [("r%d" % s, step[s] * i, 1, s) for s in step for i in range(8)] for d in range(5)}
        beat = M.rhythm(rows)
        self.assertEqual(beat, {6: (2.0, 5), 7: (2.0, 5), 8: (1.5, 5)})
        self.assertEqual(M.intervals(rows["d0"], beat), (2.0, 21, "alone"), "gaps of both speeds, at the speed of reference")
        self.assertEqual([M.at_speed(beat, s) for s in (3, 7, 9, None)][:2], [1.0, 1.0])
        self.assertAlmostEqual(M.at_speed(beat, 9), 2.0 / 1.5)
        self.assertEqual(M.rhythm({"d0": rows["d0"]}), {}, "one denizen is no beat of all")
        two = {n: [(s, t, 2, speed) for s, t, _, speed in rs] for n, rs in rows.items()}
        self.assertEqual(M.rhythm(two), {}, "with two of a name in the room a gap is not the rhythm of one")

    def test_a_fast_kind_does_not_slow_down_at_low_speeds(self):
        """2026-12-24: Duke Semiro attacks every 2.03 s at +1, where the others need 3.0, and the table said 1.4 s at +6."""
        beat = {1: (3.0, 19), 2: (2.5, 19), 6: (2.0, 13), 10: (1.5, 21)}
        run = lambda gaps, speed: [("r", sum(gaps[:i]), 1, speed, "7") for i in range(len(gaps) + 1)]
        self.assertTrue(M.fast(run([2.0] * 8, 1)))
        self.assertEqual(M.intervals(run([2.0] * 8, 1), M.fast_beat(beat))[0], 2.0)
        self.assertEqual(M.intervals(run([2.0] * 8, 1), beat)[0], 1.3, "scaled as the others are: the old fault")
        self.assertEqual({s: v for s, (v, _) in M.fast_beat(beat).items()}, {1: 2.0, 2: 2.0, 6: 2.0, 10: 1.5})
        self.assertFalse(M.fast(run([2.0] * 7, 1)), "few gaps mark nothing")
        self.assertFalse(M.fast(run([2.5] * 30, 1)))
        self.assertFalse(M.fast(run([2.0] * 20, 6)), "at the speed of reference everybody attacks every 2 s")
        self.assertFalse(M.fast(run([2.0] * 5 + [2.5] * 3, 2)), "5 of 8 can be chance")
        self.assertTrue(M.fast(run([2.0] * 7 + [4.0] * 5, 4)), "4 s is one line that we did not count")
        self.assertFalse(M.fast([(s, t, 2, v, w) for s, t, _, v, w in run([2.0] * 9, 1)]), "two of the name in the room")
        self.assertEqual((M.fast([]), M.fast_beat({})), (False, {}))

    def test_the_beat_of_ripples_40_to_49_counts_from_season_3_only(self):
        before, after = M.SEASON_3 - 1, M.SEASON_3
        self.assertEqual([M.old_beat(before, s) for s in (7, 8, 9, 10, None)], [False, True, True, False, False])
        self.assertEqual([M.old_beat(after, 8), M.old_beat(None, 8)], [False, False])

    def test_a_pause_is_not_a_rhythm(self):
        rows = [("r", t, 1) for t in (0, 2, 4, 6, 60, 62, 64)]
        self.assertEqual(M.intervals(rows), (2, 5, "alone"))


class Fit(unittest.TestCase):
    def series(self, b, wades=8, noise=0.0):
        return [(w, [(lv, (500 + 100 * w) * (1 + b * lv) * (1 + noise * (-1) ** i), 5) for i, lv in enumerate((50, 150, 250, 350))]) for w in range(wades)]

    def test_it_finds_the_growth_whatever_the_armour(self):
        f = M.fit(self.series(0.004))
        self.assertEqual((f["b"], f["r2"], f["scatter"]), (0.004, 1.0, 0.0))

    def test_it_says_how_bad_it_is(self):
        f = M.fit(self.series(0.0, noise=0.2))
        self.assertLess(f["r2"], 0.3)
        self.assertGreater(f["scatter"], 0.15)

    def test_few_series_are_no_fit(self):
        self.assertIsNone(M.fit(self.series(0.004, wades=4)))

    def test_one_level_says_nothing(self):
        self.assertIsNone(M.fit([(w, [(200, 500.0, 5), (200, 700.0, 5)]) for w in range(9)]))

    def test_to_the_reference_level(self):
        self.assertAlmostEqual(M.to_ref(1800, "cold", 0, {"cold": 0.004}), 1800 * 1.8)
        self.assertEqual(M.to_ref(1800, "unblockable", 0, {"cold": 0.004}), 1800)


class Growth(unittest.TestCase):
    def test_a_growth_whose_interval_begins_at_none_is_not_used(self):
        f = {"physical": {"hits": {"b": 0.0004, "lo": 0.0}}, "other": {"hits": {"b": 0.0038, "lo": 0.0026}}}
        self.assertEqual((M.growth(f)["physical cutting"], M.growth(f)["cold"], M.shown({"physical": {"hits": None}}, "physical")), (0.0, 0.0038, 0.0))

    def test_the_page_says_that_it_is_unverified(self):
        with open(M.PAGE_FILE, encoding="utf-8") as f:
            self.assertIn("That of cutting and blunt is UNVERIFIED", f.read())


class Factor(unittest.TestCase):
    """Deluge makes cold 30% bigger in this made table; the wades differ in armour, the denizens in size."""

    def table(self, deluge):
        db = sqlite3.connect(":memory:")
        self.addCleanup(db.close)
        db.executescript(WADES)
        db.execute("delete from hits")
        fx, levels = {}, {}
        for wade in range(8):
            for ripple in (20, 21, 22):
                wet = (wade + ripple) % 2 == 0
                fx[(wade, ripple)], levels[ripple] = ["Deluge"] if wet else ["Prey"], 200
                for i, mob in enumerate(("a frost elemental", "an undead colonel", "a fire wyrm")):
                    for kind in ("cold", "physical cutting"):
                        size = (1000 + 300 * i) * (1 + 0.1 * wade) * (1.02 if (i + ripple) % 3 else 1) * (deluge if wet and kind == "cold" else 1)
                        db.execute("insert into hits values(?, ?, ?, ?, 10, ?, 0)", (wade, ripple, mob, kind, 10 * size))
        return M.blow_factors(db, levels, {}, fx)

    def test_it_finds_the_change_and_the_type(self):
        f = self.table(1.3)
        self.assertAlmostEqual(f[("Deluge", "cold")]["ratio"], 1.3, delta=0.03)
        self.assertEqual(M.proven(f)["Deluge"], {"cold": f[("Deluge", "cold")]["ratio"]})

    def test_a_change_that_a_few_wades_make_does_not_ship(self):
        """+45% in three of six wades and nothing in the others: 20% in the middle. 98 of 100 resamples are above 1, but not 998 of 1,000: hundreds of
        comparisons are made, so that one is not enough."""
        db = sqlite3.connect(":memory:")
        self.addCleanup(db.close)
        db.executescript(WADES)
        db.execute("delete from hits")
        fx, levels = {}, {20: 200, 21: 200}
        for wade in range(6):
            for ripple in (20, 21):
                fx[(wade, ripple)] = ["Deluge"] if ripple == 20 else ["Prey"]
                for mob in ("a frost elemental", "an undead colonel"):
                    size = 1000 * (1.45 if wade < 3 and ripple == 20 else 1)
                    db.execute("insert into hits values(?, ?, ?, 'cold', 10, ?, 0)", (wade, ripple, mob, 10 * size))
        f = M.blow_factors(db, levels, {}, fx)[("Deluge", "cold")]
        self.assertGreaterEqual(f["with"], 10)
        self.assertGreater(f["ratio"], 1.1)
        self.assertLessEqual(f["lo"], 1.0)
        self.assertFalse(f["change"])

    def test_the_ticks_of_the_inferno_are_no_fire_blow_of_a_denizen(self):
        """The review of 2026-12-15: Deluge "fire x0.69" was made by inferno ticks beside real fire blows."""
        db = sqlite3.connect(":memory:")
        self.addCleanup(db.close)
        db.executescript(WADES)
        db.execute("delete from hits")
        fx, levels = {}, {20: 200, 21: 200}
        for wade in range(8):
            for ripple in (20, 21):
                fx[(wade, ripple)] = ["Blazing", "Deluge"] if ripple == 20 else ["Prey"]
                for mob in ("a fire wyrm", "a flame-scarred imp"):
                    db.execute("insert into hits values(?, ?, ?, 'fire', 10, ?, 0)", (wade, ripple, mob, 6160 if ripple == 20 else 12000))
        self.assertEqual(M.blow_factors(db, levels, {}, fx), {})

    def test_a_resample_does_not_walk_the_rows_again(self):
        db = sqlite3.connect(":memory:")
        self.addCleanup(db.close)
        db.executescript(WADES)
        db.execute("delete from hits")
        names = ["Effect%d" % i for i in range(12)]
        fx, levels = {}, {}
        for wade in range(12):
            for ripple in range(20, 40):
                fx[(wade, ripple)], levels[ripple] = [n for i, n in enumerate(names) if (wade + ripple * 7 + i * 5) % 4 == 0], 200
                db.executemany("insert into hits values(?, ?, ?, ?, 10, ?, 0)", [(wade, ripple, "denizen %d" % d, kind, 9000 + 37 * ((wade * ripple + d) % 50))
                                                                              for d in range(5) for kind in ("cold", "physical cutting")])
        start = time.process_time()
        self.assertGreater(len(M.blow_factors(db, levels, {}, fx)), 30)
        self.assertLess(time.process_time() - start, 4, "2,400 cells: 0.3 s from the sums of the wades, 20 s and more from the rows")

    def test_no_change_is_no_change(self):
        self.assertEqual(M.proven(self.table(1.0)), {})

    def test_the_table_is_without_the_effect(self):
        self.assertAlmostEqual(M.ref_of(1300, "cold", 200, ["Deluge", "Prey"], {}, {"Deluge": {"cold": 1.3}}), 1000)
        self.assertAlmostEqual(M.ref_of(1300, "cold", 200, ["Prey"], {}, {"Deluge": {"cold": 1.3}}), 1300)

    def test_the_games_number_stands_until_our_wades_prove_one(self):
        """T109: Feeble Spirit (+40% physical) and Prey on the Weak (resistances -25%) were in no blow, because `proven` wants 10 ripples of 3 wades."""
        f = M.with_stated({})
        self.assertEqual(f["Feeble Spirit"], {"physical cutting": 1.4, "physical blunt": 1.4})
        self.assertEqual((f["Prey on the Weak"]["cold"], f["Prey on the Weak"]["physical blunt"]), (1.25, 1.25))
        self.assertNotIn("unblockable", f["Prey on the Weak"], "no resistance lowers it")
        self.assertNotIn("Prey", f, "another affix: the denizens follow")
        f = M.with_stated({"Feeble Spirit": {"physical blunt": 1.33}, "Deluge": {"cold": 1.47}})
        self.assertEqual(f["Feeble Spirit"], {"physical cutting": 1.4, "physical blunt": 1.33})
        self.assertEqual(f["Deluge"], {"cold": 1.47})
        self.assertEqual(M.STATED["Feeble Spirit"]["physical blunt"], 1.4, "the source stays as it is")

    def test_a_stated_number_that_our_wades_refute_is_not_used(self):
        def row(lo, hi, n=100, wades=10):
            return {("Feeble Spirit", "physical blunt"): {"ratio": 1.0, "lo": lo, "hi": hi, "with": n, "wades": wades, "change": False}}
        self.assertEqual(M.with_stated({}, row(0.95, 1.05))["Feeble Spirit"], {"physical cutting": 1.4})
        for kept in (row(0.95, 1.45), row(0.95, 1.05, n=9), row(0.95, 1.05, wades=2), {}):
            self.assertEqual(M.with_stated({}, kept)["Feeble Spirit"]["physical blunt"], 1.4, "not enough to speak against it")

    def test_an_effect_that_we_never_met_is_exported_and_says_whose_number_it_is(self):
        measured = {"Feeble Spirit": {"physical blunt": 1.33}, "Deluge": {"cold": 1.47}}
        met = {"Deluge": {"fired": None, "hits": 40, "gives": [], "tick": None}}
        rows = M.effect_rows(met, M.with_stated(measured), measured)
        self.assertEqual(rows["Deluge"], {"factor": {"cold": 1.47}})
        self.assertEqual(rows["Feeble Spirit"], {"factor": {"physical cutting": 1.4, "physical blunt": 1.33}, "stated": ["physical cutting"]})
        self.assertEqual(rows["Prey on the Weak"]["stated"], sorted(M.GROUPS["physical"] + M.GROUPS["other"]))

    def test_the_merge_takes_a_proven_factor_before_the_games_number(self):
        def table(**row):
            return {"usual": 100, "rhythm": {}, "effects": {"Feeble Spirit": row}, "denizens": {}}
        stated, own = dict(factor={"physical blunt": 1.4}, stated=["physical blunt"]), dict(factor={"physical blunt": 1.33})
        self.assertEqual(M.merged(table(**stated), table(**own))["effects"]["Feeble Spirit"], own)
        self.assertEqual(M.merged(table(**own), table(**stated))["effects"]["Feeble Spirit"], own)
        more = dict(stated, hits=900)
        self.assertEqual(M.merged(table(**more), table(**own))["effects"]["Feeble Spirit"], own, "more hits do not make the game's number ours")
        self.assertEqual(M.merged(table(hits=900), table(**more))["effects"]["Feeble Spirit"], more, "a file from before the stated numbers does not take them out")

    def test_the_committed_file_has_the_stated_numbers_of_this_tool(self):
        self.assertEqual(M.check(), [])
        keep = M.STATED
        try:
            M.STATED = {"Feeble Spirit": dict(keep["Feeble Spirit"], **{"physical blunt": 1.2}), "New One": {"cold": 2}, "Prey on the Weak": keep["Prey on the Weak"]}
            out = M.check()
        finally:
            M.STATED = keep
        self.assertEqual(len(out), 2, out)
        self.assertIn("Feeble Spirit, physical blunt", out[0])
        self.assertIn("New One", out[1])


class Level(unittest.TestCase):
    def test_the_rows_that_are_filed(self):
        # kb/raw/live: 2026-11-21_wade-status (43), mnemosyne_resume_boons_list (36), mnemosyne_wade_status_stilled (12), 2026-12-10_airborne (38)
        self.assertEqual([M.level_of(r) for r in (43, 36, 12, 38, 1, 2, 5, 10, 48, 14, 24)], [330, 280, 85, 290, 0, 5, 30, 70, 370, 95, 175])


WADES = """create table wades(id integer primary key, class text, maxhp int, started real);
create table boons(wade int, ripple int, boon text);
create table ripples(wade int, ripple int, dlevel int, din int, minhp int, dspeed int);
create table hits(wade int, ripple int, mob text, kind text, n int, total int, biggest int);
create table deaths(wade int, ripple int, t real, killer text, boss text, denizens text, detail text);
create table kills(wade int, ripple int, mob text, n int);
create table affixes(wade int, ripple int, affix text);
create table library(boon text, description text);
insert into wades values(1, 'Runewarden', 12000, 1);
insert into affixes values(1, 36, 'Deluge'), (1, 36, 'Tundral'), (1, 36, 'Blazing');
insert into ripples values(1, 36, 280, 50000, 40, 7);
insert into hits values(1, 36, 'lesser water elemental', 'cold', 1, 3920, 3920);
insert into library values('Azure Scales', 'Gain 25% resistance to cold damage.'), ('Frost Soul', 'Gain immunity to cold damage for 60 seconds at the start of each new ripple.'),
  ('Sinuosity', 'Your scales reduce physical damage by an additional 15%, but your ability to resist cold is reduced by 10%.'), ('Oxygenated', 'You are immune to the asthma affliction.'),
  ('Cold Mastery', 'Your cold damage is increased by 15% and you gain 10% cold resistance.');
"""


class Store(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.dir)
        self.out, self.profile, self.client = (os.path.join(self.dir, x) for x in ("out", "profile", "client"))
        os.makedirs(self.client)
        os.makedirs(os.path.join(self.profile, "wades", "deaths"))
        self.db = os.path.join(self.dir, "wades.db")
        with contextlib.closing(sqlite3.connect(self.db)) as c:
            c.executescript(WADES)
            c.execute("insert into deaths values(1, 36, ?, 'a lesser water elemental', null, '{\"a lesser water elemental\": 2}', ?)",
                      (EPOCH + 31, json.dumps({"log": "deaths/2026-12-15_100631.txt"})))
            c.commit()
        with open(os.path.join(self.profile, "wades", "deaths", "2026-12-15_100631.txt"), "w", encoding="utf-8") as f:
            f.write("10:06:29.888 %s\n10:06:29.889 Health lost: 3920 (cold).\n" % WAVE)
        p = mock.patch.dict(os.environ, {"LEVI_WADE_RAW": self.client})
        p.start()
        self.addCleanup(p.stop)
        self.raw = os.path.join(self.client, "2026-12-15_094026_Runewarden.log")

    def build(self):
        return M.build(self.db, self.profile, self.out, now=EPOCH + 100)[0]["lesser water elemental"]

    def count(self, sql):
        with contextlib.closing(sqlite3.connect(os.path.join(self.out, "mobs.db"))) as c:
            return c.execute(sql).fetchone()[0]

    def test_the_death_log_alone(self):
        r = self.build()
        self.assertEqual((r["blows"], r["every"], r["enough"], r["killed"]), (1, None, False, 1))

    def test_the_raw_record_takes_the_place_of_the_death_log(self):
        self.build()
        record(self.raw, water_lines())
        r = self.build()
        self.assertEqual((r["attacks"], r["blow"]["max"], r["every"]), (10, 3920, 2.0))
        self.assertEqual(self.count("select count(*) from sources"), 1)

    def test_twice_is_once_and_a_file_that_is_gone_keeps_its_rows(self):
        record(self.raw, water_lines())
        self.build()
        with mock.patch.object(M, "read_raw", side_effect=AssertionError("read again")):
            self.assertEqual(self.build()["attacks"], 10)
        os.remove(self.raw)
        self.assertEqual(self.build()["attacks"], 10)

    def test_a_record_that_grew_is_read_again(self):
        lines = water_lines()
        record(self.raw, lines[:200])
        self.assertEqual(self.build()["attacks"], 3, "two of the record, and the blow of the death log that the record does not reach yet")
        record(self.raw, lines)
        self.assertEqual(self.build()["attacks"], 10)

    def test_a_broken_file_stops_nothing_and_the_last_numbers_stay(self):
        record(self.raw, water_lines())
        self.build()
        os.makedirs(os.path.join(self.out, "raw"))
        with open(os.path.join(self.out, "raw", "2026-12-16_100000_Magi.log.gz"), "wb") as f:
            f.write(b"\x1f\x8b\x08 not a whole file")
        self.assertEqual(self.build()["attacks"], 10)
        with mock.patch.object(M, "read_sources", side_effect=OSError("disk")), self.assertRaises(OSError):
            self.build()
        self.assertEqual(self.count("select count(*) from mob"), 1)

    def test_a_row_that_is_null_costs_that_row_only_and_is_said(self):
        lines = water_lines()
        record(self.raw, lines[:60] + ["10:06:12.000 T null", "10:06:12.000 I add null", '10:06:12.000 I list [null]', '10:06:12.000 I add {"name":"a thing"}',
                                       '10:06:12.000 T {"id":"337411","hpperc":[]}'] + lines[60:])
        self.assertEqual(self.build()["attacks"], 10)
        with open(os.path.join(self.out, "auto.log"), encoding="utf-8") as f:
            self.assertIn("3 rows skipped, the first: T null", f.read())

    def test_a_fault_of_our_own_in_one_file_does_not_stop_the_others(self):
        record(self.raw, water_lines())
        with mock.patch.object(M, "read_raw", side_effect=KeyError("id")):
            self.assertEqual(self.build()["attacks"], 1, "the death log is still read")
        with open(os.path.join(self.out, "auto.log"), encoding="utf-8") as f:
            self.assertIn("cannot be read: KeyError", f.read())

    def test_a_fault_while_the_tables_are_made_leaves_the_last_ones(self):
        record(self.raw, water_lines())
        self.build()
        with mock.patch.object(M, "effects", side_effect=ValueError("boom")), self.assertRaises(ValueError):
            self.build()
        self.assertEqual(self.count("select count(*) from mob"), 1)
        with mock.patch.object(M, "MADE_NEW", M.MADE_NEW + "create table mob(again int);"), self.assertRaises(sqlite3.OperationalError):
            self.build()
        self.assertEqual((self.count("select count(*) from mob"), self.count("select count(*) > 0 from meta")), (1, 1))

    def test_no_write_lock_through_the_slow_part(self):
        record(self.raw, water_lines())
        real = M.aggregate

        def slow(db, src, now):
            with contextlib.closing(sqlite3.connect(os.path.join(self.out, "mobs.db"), timeout=0)) as other:
                other.execute("insert or ignore into names values('another build')")
                other.commit()
            return real(db, src, now)
        with mock.patch.object(M, "aggregate", slow):
            self.assertEqual(self.build()["attacks"], 10)

    def test_the_killing_blow_is_no_blow_of_the_numbers(self):
        with open(os.path.join(self.profile, "wades", "deaths", "2026-12-15_100631.txt"), "a", encoding="utf-8") as f:
            f.write("10:06:29.890 10:06:29:889 [8520] [100] |(337411|33%%)|[ [ shiv ]]  \n10:06:31.888 %s\n10:06:31.889 Health lost: 624 (cold).\n"
                    "10:06:31.890 You have been slain by a lesser water elemental.\n" % WAVE)
        r = self.build()
        self.assertEqual((r["attacks"], r["blows"], r["blow"]["median"], r["lines"][0]["blow"]["n"]), (2, 1, 3920, 1))

    def hits(self, *rows):
        with contextlib.closing(sqlite3.connect(self.db)) as c:
            c.executemany("insert into hits values(?, ?, ?, ?, ?, ?, ?)", rows)
            c.execute("insert into affixes values(1, 37, 'Prey')")
            c.commit()

    def test_a_rough_row_holds_no_tick_and_no_bleeding(self):
        """"elite mhun keeper": 13 of 13 fire hits came under Blazing, mean 871; the inferno's own was 873."""
        self.hits((1, 36, "an elite mhun keeper", "fire", 13, 13 * 871, 900), (1, 36, "an elite mhun keeper", "physical cutting", 15, 15 * 700, 800),
                  (1, 37, "an elite mhun keeper", "physical cutting", 15, 15 * 700, 800), (1, 37, "an elite mhun keeper", "raw", 50, 900, 30))
        records, meta = M.build(self.db, self.profile, self.out, now=EPOCH + 100)
        keeper = records["elite mhun keeper"]
        self.assertEqual({k: v["n"] for k, v in keeper["hits"].items()}, {"physical cutting": 30})
        rows = M.export_rows(records, meta)
        self.assertEqual({k: v["share"] for k, v in rows["denizens"]["elite mhun keeper"]["types"].items()}, {"physical cutting": 100})
        self.assertEqual(rows["effects"]["Feeble Spirit"]["stated"], sorted(M.GROUPS["physical"]), "the export says whose number a factor is")

    def test_the_export_keeps_the_better_measured_row_of_the_two_computers(self):
        """2026-12-22: a plain export from the laptop made 15 measured denizens of the desktop rough, and dropped 4."""
        def table(usual, rhythm, **rows):
            return {"usual": usual, "rhythm": rhythm, "effects": {"Blazing": {"n": usual, "blow": usual}}, "denizens": rows}
        old = table(1000, {"6": 2.0, "7": 9.0}, a={"n": 50, "blow": 500, "x": 0.5}, b={"n": 40, "blow": 400, "x": 0.4, "every": 3.1, "every_n": 9}, gone={"n": 9, "blow": 900, "x": 0.9})
        new = table(500, {"7": 2.1}, a={"n": 300, "blow": 700, "rough": True}, b={"n": 90, "blow": 450, "x": 0.9}, fresh={"n": 200, "blow": 1000, "x": 2.0})
        got = M.merged(new, old)
        self.assertEqual({k: (r["n"], r["x"]) for k, r in got["denizens"].items()}, {"a": (50, 1.0), "b": (90, 0.9), "fresh": (200, 2.0), "gone": (9, 1.8)})
        self.assertEqual((got["usual"], got["rhythm"], got["effects"]["Blazing"]["n"]), (500, {"6": 2.0, "7": 2.1}, 1000))
        self.assertEqual((got["denizens"]["b"]["every"], got["denizens"]["b"]["every_n"]), (3.1, 9), "the better row has no beat: the other one's stays")
        self.assertNotIn("every", new["denizens"]["b"])
        self.assertEqual(old["denizens"]["gone"]["x"], 0.9)     # the inputs stay as they were

    def test_the_merge_keeps_the_beat_and_its_mark_together(self):
        def table(**row):
            return {"usual": 100, "rhythm": {}, "effects": {}, "denizens": {"duke": dict({"n": 50, "blow": 100, "x": 1.0}, **row)}}
        def got(new, old):
            r = M.merged(table(**new), table(**old))["denizens"]["duke"]
            return r["n"], r["every"], r["every_n"], r.get("fast")
        never = dict(n=90, every=1.4, every_n=60)                   # a row from before v4.7.847: nobody asked
        self.assertEqual(got(dict(every=2.0, every_n=47, fast=True), never), (90, 2.0, 47, True))
        self.assertEqual(got(dict(every=2.5, every_n=47, fast=False), never), (90, 1.4, 60, None))
        self.assertEqual(got(dict(every=2.0, every_n=9, fast=True), dict(n=90, every=2.5, every_n=60, fast=False)), (90, 2.5, 60, False), "more gaps win")
        self.assertEqual(got(dict(every=2.0, every_n=9, fast=True), dict(n=90, every=None)), (90, 2.0, 9, True))

    def test_a_record_of_a_fast_kind_comes_out_of_the_export_with_its_mark(self):
        """10 attacks at 2.0 s in a record of speed +1, where all the others need 3.0 s."""
        lines = [x.replace("speed increased by:   7", "speed increased by:   1") for x in water_lines()]
        self.assertNotEqual(lines, water_lines())
        record(self.raw, lines)
        with mock.patch.object(M, "rhythm", lambda rows: {1: (3.0, 5), 6: (2.0, 5)}):
            records, meta = M.build(self.db, self.profile, self.out, now=EPOCH + 100)
        row = M.export_rows(records, meta)["denizens"]["lesser water elemental"]
        self.assertEqual((row["every"], row["fast"]), (2.0, True), "scaled as the others are it said 1.3")
        data = {"ref": 200, "usual": 1, "growth": {"physical": 0, "other": 0}, "rhythm": {}, "effects": {}, "denizens": {"a": dict(row, x=1.0), "b": dict(row, x=1.0, fast=False)}}
        self.assertEqual([x.count("e=2.0,q=true") for x in M.lua(data).splitlines() if x.startswith(("  a=", "  b="))], [1, 0])

    def test_the_fire_of_volcanic_is_its_own_and_no_denizens(self):
        """2026-12-22: Volcanic burns with the line of Blazing. "buckawn swordsman": 13 fire hits, the biggest 1,964 = the tick; and its 72 ticks
        moved the tick of Blazing from 808 to 926."""
        self.hits((1, 37, "a buckawn swordsman", "fire", 13, 17450, 1964), (1, 37, "a buckawn swordsman", "physical cutting", 30, 30 * 871, 1503))
        with contextlib.closing(sqlite3.connect(self.db)) as c:
            c.execute("update affixes set affix = 'Volcanic' where ripple = 37")
            c.commit()
        with contextlib.closing(M.dd.ro(self.db)) as src, contextlib.closing(sqlite3.connect(":memory:")) as db:
            db.executescript(M.DB)
            db.execute("insert into sources(key, kind) values('r', 'raw')")
            for ripple, amount, on in ((36, 555, ["Blazing"]), (37, 1956, ["Volcanic"])):
                db.executemany("insert into hazards values('r', ?, 'burning ground', ?, 'fire', ?, 280, ?, '[]', 33700)",
                               [(1000 * ripple + 5 * i, amount, ripple, json.dumps(on)) for i in range(10)])
            fx = M.effects_of(src)
            got = M.effects(db, src, fx, {})
        self.assertEqual({k: (got[k]["tick"]["n"], got[k]["tick"]["median"]) for k in ("Blazing", "Volcanic")}, {"Blazing": (10, 555), "Volcanic": (10, 1956)})
        self.assertEqual(M.effect_rows(got, {})["Volcanic"], {"blow": 1956, "type": "fire", "n": 10, "every": 5})
        records = M.build(self.db, self.profile, self.out, now=EPOCH + 100)[0]
        self.assertEqual(set(records["buckawn swordsman"]["hits"]), {"physical cutting"})
        self.assertEqual(M.proof({"fx": ["Volcanic"], "marks": ["Blazing"]}, "burning"), "effect")

    def test_fire_in_a_ripple_with_no_inferno_is_the_denizens(self):
        self.hits((1, 37, "a fire wyrm", "fire", 30, 30 * 500, 800))
        self.assertEqual(M.build(self.db, self.profile, self.out, now=EPOCH + 100)[0]["fire wyrm"]["hits"]["fire"]["n"], 30)

    def test_a_ripple_whose_effects_nobody_wrote_down_can_have_had_the_inferno(self):
        self.hits((1, 38, "a fire wyrm", "fire", 30, 30 * 500, 800), (1, 38, "a fire wyrm", "cold", 30, 30 * 500, 800), (1, 3, "a fire wyrm", "fire", 9, 900, 100))
        self.assertEqual({k: v["n"] for k, v in M.build(self.db, self.profile, self.out, now=EPOCH + 100)[0]["fire wyrm"]["hits"].items()}, {"cold": 30, "fire": 9})

    def run_main(self, *args):
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            code = M.main(list(args) + ["--db", self.db, "--out", self.out, "--profile", self.profile])
        return code, buf.getvalue()

    def test_a_build_by_hand_waits_for_nobody_and_never_runs_beside_another(self):
        record(self.raw, water_lines())
        self.assertEqual(self.run_main("build")[0], 0)
        self.assertFalse(os.path.exists(os.path.join(self.out, "lock")))
        with wade_report.Lock(self.out):
            with self.assertRaises(SystemExit):
                self.run_main("build")
            with mock.patch.object(M, "build", side_effect=AssertionError("show must not build")):
                code, text = self.run_main("show", "a", "lesser", "water", "elemental")
        self.assertEqual(code, 0)
        self.assertIn("one attack every 2.0 s at speed +7 (9 gaps, one in the room)", text)
        self.assertIn("its own: asthma 4/4", text)

    def test_a_page_is_written_beside_its_place_first(self):
        path = os.path.join(self.dir, "page.md")
        M.write(path, "the old page")
        with mock.patch.object(M.os, "replace", side_effect=OSError("in use")), self.assertRaises(OSError):
            M.write(path, "the new page")
        with open(path, encoding="utf-8") as f:
            self.assertEqual(f.read(), "the old page")
        self.assertEqual([n for n in os.listdir(self.dir) if n.startswith("page.md.")], [])

    def test_a_death_after_the_end_of_the_record_keeps_its_log(self):
        record(self.raw, water_lines()[:200])
        self.assertEqual(self.build()["attacks"], 3)

    def test_no_time_left_leaves_the_file_for_the_next_run(self):
        record(self.raw, water_lines())
        with contextlib.closing(M.dd.ro(self.db)) as src, contextlib.closing(sqlite3.connect(":memory:")) as db:
            db.executescript(M.DB)
            self.assertGreaterEqual(M.read_sources(db, src, self.profile, self.out, EPOCH, budget=-1), 1)
            self.assertEqual(db.execute("select count(*) from attacks").fetchone()[0], 0)

    def test_the_page_says_it_in_words(self):
        record(self.raw, water_lines())
        self.build()
        with open(os.path.join(self.out, "mobs", "elemental.md"), encoding="utf-8") as f:
            text = f.read()
        self.assertIn("one attack every 2.0 s at speed +7 (9 gaps, one in the room)", text)
        self.assertIn("3,920 cold, biggest 3,920, for the WHOLE ROOM", text)
        self.assertIn("Against cold (27% of its damage): Frost Soul (immune), Azure Scales 25%, Cold Mastery 10%", text)
        self.assertIn("Against asthma: Oxygenated.", text)
        self.assertIn("It killed us under: ripple 36 Blazing + Deluge + Tundral.", text)
        self.assertIn("its own: asthma 4/4", text)
        self.assertIn("NOT ENOUGH DATA to compare", text)
        self.assertIn("| 36 (1) | +280 | Blazing + Deluge + Tundral | cold 3,920 (1, 3,920) |", text)
        with open(os.path.join(self.out, "mobs", "effects.md"), encoding="utf-8") as f:
            effects = f.read()
        self.assertIn("4 blows of its own: 555 fire, biggest 555", effects)
        self.assertIn("they denizens may just be", effects)

    def test_following_under_prey_is_kept_apart(self):
        body = ["10:06:01.000 | You wade 36 ripples deep into the tides of memory:", "10:06:01.000 | Ongoing effects:", "10:06:01.000 | -----",
                "10:06:01.000 | Prey:    All.", "10:06:01.000 | -----", "10:06:01.001 P x", "10:06:02.000 I list [%s]" % Traits.ITEM, '10:06:02.000 R {"num":1}',
                "10:06:02.001 P x"] + Traits.HIT + Traits.LEAVE + Traits.COMES
        record(self.raw, body)
        self.assertEqual(self.build()["follow"], [0, 0, 1, 1])

    def test_a_level_row_that_changed_is_said(self):
        with contextlib.closing(sqlite3.connect(self.db)) as c:
            c.execute("update ripples set dlevel = 300")
            c.commit()
        self.assertIn("THE LEVEL ROW CHANGED at ripple 36", M.summary(*M.build(self.db, self.profile, self.out)))


class Learned(unittest.TestCase):
    def test_a_line_that_names_nobody(self):
        db = sqlite3.connect(":memory:")
        self.addCleanup(db.close)
        db.executescript(M.DB)
        wind, bolt = "a scorching wind sweeps over you", "a strange bolt strikes you"
        for i in range(4):
            db.execute("insert into nameless values('s', ?, ?, '', '[]', 1, 1, null, '[]', ?)", (i, wind, json.dumps(["unbound firestorm elemental"] + (["imp"] if i else []))))
            db.execute("insert into nameless values('s', ?, ?, '', '[]', 1, 1, null, '[]', ?)", (i, bolt, json.dumps(["imp", "lion"])))
        self.assertEqual(M.learn(db), {wind: "unbound firestorm elemental"})


class Package(unittest.TestCase):
    """The files that the package and the knowledge base carry."""

    def setUp(self):
        self.dir = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.dir)
        for name in ("JSON_FILE", "LUA_FILE", "PAGE_FILE"):
            new = os.path.join(self.dir, os.path.basename(getattr(M, name)))
            shutil.copy(getattr(M, name), new)
            p = mock.patch.object(M, name, new)
            p.start()
            self.addCleanup(p.stop)

    def change(self, path, old, new):
        with open(path, encoding="utf-8") as f:
            text = f.read()
        self.assertIn(old, text)
        M.write(path, text.replace(old, new, 1))

    def test_the_files_in_the_repository_pass(self):
        self.assertEqual(M.check(), [])

    def test_a_type_of_two_words_is_still_lua(self):
        data = M.load_json()
        data["denizens"]["a b"] = {"n": 20, "rough": True, "blow": 1, "types": {"?": {"typical": 1, "share": 60}, "divine fire": {"typical": 1, "share": 40}}}
        self.assertIn('t={["?"]={1,false,60},["divine fire"]={1,false,40}}', M.lua(data))

    def test_an_edit_by_hand_fails(self):
        self.change(M.LUA_FILE, '["lesser water elemental"]={n=', '["lesser water elemental"]={n=1')
        self.assertIn("020_Denizen_Blows_Data.lua is not what denizen-blows.json gives", M.check()[0])

    def test_a_private_name_fails(self):
        self.change(M.JSON_FILE, '"lesser water elemental"', '"leviticus"')
        M.render()
        self.assertIn("not a game fact: leviticus", M.check())

    def test_a_table_behind_the_records_is_a_warning_and_no_failure(self):
        """2026-12-24: 100 of 199 denizens were behind for two days, and only a line in a report said so."""
        made = os.path.join(self.dir, "mobs.db")
        def store(**records):
            with contextlib.closing(sqlite3.connect(made)) as c:
                c.execute("drop table if exists mob")
                c.execute("create table mob(name text, record text)")
                c.executemany("insert into mob values(?, ?)", [(n, json.dumps(dict({"name": n, "enough": True, "blows": 50, "total": 0}, **r))) for n, r in records.items()])
                c.commit()
        def run():
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                code = M.main(["--check", "--out", self.dir])
            return code, buf.getvalue().strip()
        fine = "denizen blows: the Lua table and the page match denizen-blows.json"
        self.assertEqual(run(), (0, fine), "CI: no mobs.db")
        store(**{"zz mob %d" % i: {} for i in range(M.STALE_ROWS)})
        self.assertEqual(run(), (0, fine), "a few new ones wait for the next release")
        store(**{"zz mob %d" % i: {} for i in range(M.STALE_ROWS + 1)})
        self.assertEqual(run(), (0, fine + "; WARNING: the table is behind this computer's records for 21 of 21 denizens: run python -B tools/mob_db.py export before the release"))
        store(**{"zz stormshaper": {"total": M.STALE_DAMAGE}})
        self.assertIn("behind this computer's records for 1 of 1 denizens (no row at all: zz stormshaper)", run()[1])
        with open(made, "w") as f:
            f.write("no database, longer than the sixteen bytes of a header" * 40)
        code, text = run()
        self.assertEqual(code, 0)
        self.assertIn("WARNING: not compared with the records of this computer", text)

    def test_too_large_fails(self):
        with mock.patch.object(M, "LUA_MAX", 1000):
            self.assertIn("the Lua table has more than 1000 bytes", M.check())


class Report(unittest.TestCase):
    def test_a_fault_never_stops_the_report(self):
        class Stop(Exception):
            pass
        out = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, out)
        with mock.patch.object(wade_report.wade_db, "build", return_value=("P", [], {"rows": 0, "bad_rows": 0})), mock.patch.object(wade_report.wade_death, "settle"), \
                mock.patch.object(wade_report.denizen_deaths, "build"), mock.patch.object(wade_report.mob_db, "build", side_effect=ValueError("boom")) as b, \
                mock.patch.object(wade_report.wade_stats, "analyse", side_effect=Stop()):
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf), self.assertRaises(Stop):
                wade_report.run("PROF", out, offline=True, fresh=True)
        self.assertIn("mobs: failed: boom", buf.getvalue())
        self.assertEqual(b.call_args[0][:3], ("P", "PROF", out))
        with open(os.path.join(out, "auto.log"), encoding="utf-8") as f:
            self.assertIn("mobs: failed: ValueError: boom", f.read(), "a run for new numbers alone prints to nowhere")

    def test_the_section_of_the_page(self):
        self.assertIn("No record in this run", wade_report.mob_section({"mobs": None}))


if __name__ == "__main__":
    unittest.main()
