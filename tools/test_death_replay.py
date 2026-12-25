"""Tests for tools/death_replay.py (the generator of death replay drafts). The Lua suite runs the scenarios themselves
(src_new/tests/test_death_replays.lua); this file tests the extraction and, first of all, the privacy rule: no line of
another player (a channel, a tell, a say, a death announcement) reaches the draft.

    python -B tools/test_death_replay.py
"""
import contextlib
import glob
import importlib.util
import io
import os
import re
import sys
import tempfile
import time
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
spec = importlib.util.spec_from_file_location("death_replay", os.path.join(HERE, "death_replay.py"))
dr = importlib.util.module_from_spec(spec)
spec.loader.exec_module(dr)

DEATH = "2026-12-14_101500"

# A made-up death: the ripple starts, the explorer walks from 500 east into 501 (a clean room), then south into 502 with
# two denizens; a hit; a panic tumble back north; death. Lines of other players are mixed in: they must not reach the draft.
RAW = """# ripple 39, slain by a lesser fire elemental, Serpent, v4.7.675
10:13:50.000 You wade 39 ripples deep into the tides of memory:
10:13:50.100 Amid ash and flame.
10:13:50.100 You see exits leading east and south.
10:13:50.100 10:13:50:100 [10000] [100] ||[]
10:14:00.000 (MNEM): [explore] room clear -> moving e.
10:14:00.200 Burning crater.
10:14:00.200 You see exits leading west and south.
10:14:00.200 10:14:00:200 [10000] [100] ||[]
10:14:05.000 (Party): Zelphar says, "meet me at the stones."
10:14:05.100 Zelphar tells you, "where are you?"
10:14:05.200 Arcturus has been slain in the Oniar Estate by Minkai Shin.
10:14:10.000 (MNEM): [explore] room clear -> moving s.
10:14:10.300 Raging lava rapids.
10:14:10.300 You see exits leading north and east.
10:14:10.300 10:14:10:300 [10000] [100] |(900001|100%)|[]
10:14:11.000 As a lesser fire elemental flares brightly, the area is blanketed with ash.
10:14:11.001 Health lost: 2803 (fire).
10:14:11.002 Health lost: 3398 (asphyxiation).
10:14:11.003 10:14:11:003 [3799] [100] |(900001|97%)|[]
10:14:11.500 You begin to tumble agilely to the north.
10:14:11.500 10:14:11:500 [3799] [100] |(900001|97%)|[]
10:14:11.520 You tumble out of the room.
10:14:11.520 Burning crater.
10:14:11.520 You see exits leading west and south.
10:14:11.520 10:14:11:520 [3799] [100] |(900001|97%)|[]
10:14:15.000 You have been slain by a lesser fire elemental.
10:14:15.000 (MNEM): [explore] off (slain).
"""

DECISIONS = """# LEVI decision log | version 4.7.675 | started 2026-12-14 10:00:00 | class Serpent
10:13:50.200 D 1 swarm | hold nothing | facts hp=100 mp=100 eq=1 bal=1 den=0 tgt=- room=500 shield=0 prone=0 class=Serpent
10:14:00.300 D 2 swarm | hold nothing | facts hp=100 mp=100 eq=1 bal=1 den=0 tgt=- room=501 shield=0 prone=0 class=Serpent
10:14:10.302 D 3 target | pick a lesser fire elemental: rank 346 on the target list of  (#900001); the old target none is gone | facts hp=100 mp=100 eq=1 bal=1 den=2 tgt=- room=502 shield=0 prone=0 class=Serpent
10:14:10.400 D 5 target | pick Zelphar: rank 1 on the target list of  (#123456); a player is no mob | facts hp=100 mp=100 eq=1 bal=1 den=2 tgt=900001 room=502 shield=0 prone=0 class=Serpent
10:14:11.000 D 4 swarm | pick panic: DYING FAST (37% hp) -- Roll Hide tumble n sheds all pursuers | sent cq all + setalias lvmove stand/tumble n + queue addclear free lvmove | facts hp=37 mp=100 eq=1 bal=1 den=2 tgt=900001 room=502 shield=0 prone=0 class=Serpent
"""

ANALYSIS = """WHAT HAPPENED
- We walked into 502.

WHERE IT WAS LOST
- At 10:14:11.000 the panic went north.

THE CHANGE
- Take the east door.
"""


def write(folder, name, text):
    path = os.path.join(folder, name)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(text)
    return path


class Fixture(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.profile = os.path.join(self.tmp.name, "profile")
        self.wades = os.path.join(self.tmp.name, "wades")
        self.raw = write(self.profile, os.path.join("wades", "deaths", DEATH + ".txt"), RAW)
        self.dec = write(self.profile, os.path.join("decisions", "2026-12-14_100000_Serpent.log"), DECISIONS)
        self.analysis = write(self.wades, os.path.join("deaths", DEATH + ".md"), ANALYSIS)
        self.out = os.path.join(self.tmp.name, "out", DEATH + ".lua")

    def tearDown(self):
        self.tmp.cleanup()

    def run_main(self, *extra):
        err = io.StringIO()
        with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(err):
            code = dr.main([DEATH, "--profile", self.profile, "--wades", self.wades, "--from", "10:14:00",
                            "--out", self.out] + list(extra))
        return code, err.getvalue()

    def draft(self):
        with open(self.out, encoding="utf-8") as fh:
            return fh.read()


class Privacy(Fixture):
    def test_no_line_of_another_player_reaches_the_draft(self):
        code, _ = self.run_main()
        self.assertEqual(code, 0)
        text = self.draft()
        for word in ("Zelphar", "Arcturus", "Minkai", "meet me", "tells you", "(Party)"):
            self.assertNotIn(word, text)
        self.assertIn("3 line(s) of other players", text)

    def test_the_last_check_refuses_a_channel_line_in_the_output_and_writes_nothing(self):
        # The analysis is ours, but it is copied into the TODOs: a channel line in it must stop the write.
        write(self.wades, os.path.join("deaths", DEATH + ".md"),
              ANALYSIS.replace("- Take the east door.", "- (Party): Zelphar says, \"take the east door.\""))
        code, err = self.run_main()
        self.assertEqual(code, 3)
        self.assertIn("another player's line", err)
        self.assertFalse(os.path.exists(self.out))

    def test_a_boon_is_held_by_a_line_of_the_game_and_not_by_our_own_echo(self):
        with open(self.raw, encoding="utf-8") as f:
            text = f.read()
        ours, game = "10:14:00.050 (MNEM): affix Prey: only Roll Hide or Convocation helps.\n", "10:14:00.050 You roll up in your Roll Hide.\n"
        for row, held in ((ours, False), (game, True)):
            write(os.path.dirname(self.raw), os.path.basename(self.raw), text.replace("10:14:00.200 Burning crater.", row + "10:14:00.200 Burning crater.", 1))
            self.assertEqual(self.run_main()[0], 0)
            self.assertEqual("mnemRollHide" in self.draft(), held, row)
            self.assertNotIn("mnemConvocation", self.draft())
            os.remove(self.out)                                     # the tool writes over no draft

    def test_a_room_under_a_roof_says_so(self):
        # Without it the replay flies out of a room where no flight is possible (2026-12-14_153804, room 69788).
        with open(self.raw, encoding="utf-8") as f:
            text = f.read()
        glance = "10:14:09.970 Glancing to the south, you see:\n10:14:09.970 A deep cave. (indoors)\n10:14:09.970 You see exits leading north.\n"
        write(os.path.dirname(self.raw), os.path.basename(self.raw),
              text.replace("Amid ash and flame.", "Amid ash and flame. (indoors)").replace("Raging lava rapids.", "Raging lava rapids. (indoors)")
              .replace("10:14:11.520 Burning", glance.replace("10:14:09.970", "10:14:11.490") + "10:14:11.520 Burning"))
        self.assertEqual(self.run_main()[0], 0)
        out = self.draft()
        self.assertIn("    indoors = true, --", out)                                   # where the window opens
        rooms = {int(m.group(1)): "indoors = true" in m.group(0) for m in re.finditer(r"at = .*room = (\d+).*", out)}
        self.assertEqual(rooms, {501: False, 502: True})                               # and a glance marks no room of ours
        os.remove(self.out)                                                            # the glance alone, in the packet of an outdoor arrival
        write(os.path.dirname(self.raw), os.path.basename(self.raw),
              text.replace("10:14:11.520 Burning", glance.replace("10:14:09.970", "10:14:11.520") + "10:14:11.520 Burning"))
        self.assertEqual(self.run_main()[0], 0)
        self.assertNotIn("indoors = true", self.draft())

    def test_the_patterns(self):
        for line in ('(Party): Bob says, "hi."', 'Bob tells you, "hi."', 'You tell Bob, "hi."', '(Web): Bob: hi',
                     "Arcturus has been slain in the Oniar Estate by Minkai Shin.", '[Clan]: Bob: hi',
                     "Armali has bled out, slain by the might of a Chancellor.", 'Bob says, "hi."'):
            self.assertTrue(dr.private(line), line)
        for line in ("(MNEM): [explore] room clear -> moving s.", "(LEVI): Now targeting: 900001", "Health lost: 2803 (fire).",
                     "You have slain a muscular angelic razer.", "[System]: Added LVMOVE to your free queue.",
                     "You see exits leading north and east."):
            self.assertFalse(dr.private(line), line)


class MissingInputs(Fixture):
    """Review of 2064de23: each missing input ends with a message and an exit code, never a traceback."""

    def test_no_analysis_still_makes_a_draft_and_says_so(self):
        os.remove(self.analysis)
        code, _ = self.run_main()
        self.assertEqual(code, 0)
        self.assertIn("-- No analysis (.wades/deaths/%s.md)" % DEATH, self.draft())

    def test_no_decision_log_is_no_draft(self):
        os.remove(self.dec)
        code, err = self.run_main()
        self.assertEqual(code, 2)
        self.assertIn("no decision log of 2026-12-14 or the day before", err)
        self.assertFalse(os.path.exists(self.out))

    def test_a_text_with_a_header_and_no_stamped_line_is_no_draft(self):
        write(self.profile, os.path.join("wades", "deaths", DEATH + ".txt"), RAW.splitlines()[0] + "\n")
        code, err = self.run_main()
        self.assertEqual(code, 2)
        self.assertIn("no draft: no time-stamped line", err)
        self.assertFalse(os.path.exists(self.out))


class AfterMidnight(unittest.TestCase):
    """A death shortly after midnight: the session's decision log started the day before (review of 2064de23)."""

    def test_the_log_of_the_day_before_names_the_rooms(self):
        death = "2026-12-14_000130"
        raw = ("# ripple 39, slain by a lesser fire elemental, Serpent, v4.7.675\n"
               "23:59:50.000 Burning crater.\n"
               "23:59:50.000 You see exits leading west and south.\n"
               "00:01:00.000 (MNEM): [explore] room clear -> moving s.\n"
               "00:01:00.300 Raging lava rapids.\n"
               "00:01:00.300 You see exits leading north and east.\n"
               "00:01:00.300 00:01:00:300 [10000] [100] ||[]  \n"
               "00:01:30.000 You have been slain by a lesser fire elemental.\n")
        dec = ("# LEVI decision log | version 4.7.675 | started 2026-12-13 23:00:00 | class Serpent\n"
               "23:59:50.100 D 1 swarm | hold nothing | facts hp=100 den=0 room=501 class=Serpent\n"
               "00:01:00.302 D 2 swarm | hold nothing | facts hp=100 den=0 room=502 class=Serpent\n")
        with tempfile.TemporaryDirectory() as tmp:
            profile = os.path.join(tmp, "profile")
            write(profile, os.path.join("wades", "deaths", death + ".txt"), raw)
            write(profile, os.path.join("decisions", "2026-12-13_230000_Serpent.log"), dec)
            self.assertEqual(dr.find_decisions(profile, "2026-12-14", 90),
                             [os.path.join(profile, "decisions", "2026-12-13_230000_Serpent.log")])
            out = os.path.join(tmp, "out.lua")
            with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
                code = dr.main([death, "--profile", profile, "--wades", os.path.join(tmp, "w"), "--out", out])
            self.assertEqual(code, 0)
            with open(out, encoding="utf-8") as fh:
                text = fh.read()
            self.assertIn('room = 502, dir = "south"', text)
            # 23:59:50 is the evening before: the map before the window, not a room after the death.
            self.assertIn('{ 501, nil, { "west", "south" } }, -- 23:59:50.000', text)
            self.assertIn("maxhp = 10000, room = 501,", text)   # we stand in 501 when the window opens
            self.assertNotIn("room = 501, dir", text)        # and it is no arrival after the death


class CommittedScenarios(unittest.TestCase):
    def test_no_committed_scenario_holds_a_line_of_another_player(self):
        # A scenario is edited by hand after the draft: the same last check runs over every file in git.
        files = sorted(glob.glob(os.path.join(dr.SCEN, "*.lua")))
        self.assertTrue(files)
        for path in files:
            with open(path, encoding="utf-8") as fh:
                dr.refuse_private(fh.read().splitlines())


class Extraction(Fixture):
    def test_rooms_exits_walks_and_the_map_before_the_window(self):
        self.assertEqual(self.run_main()[0], 0)
        text = self.draft()
        self.assertIn('{ 500, nil, { "east", "south" } }', text)           # walked before the window: the map
        self.assertIn('room = 501, dir = "east", exits = { "west", "south" }', text)
        self.assertIn('room = 502, dir = "south", exits = { "north", "east" }', text)
        self.assertIn('room = 501, dir = "north"', text)                     # the tumble's landing, named by the edge
        self.assertIn('walk = "s"', text)
        self.assertIn('line = "You begin to tumble agilely to the north."', text)
        self.assertIn('ripple = 39', text)
        self.assertIn('draft = true', text)

    def test_gmcp_comes_before_the_text_of_its_packet(self):
        self.assertEqual(self.run_main()[0], 0)
        lines = self.draft().splitlines()
        vit = next(i for i, l in enumerate(lines) if "vit = { hp = 3799" in l)
        hit = next(i for i, l in enumerate(lines) if "hit = { 2803" in l)
        self.assertLess(vit, hit)                     # the prompt's vitals go first
        self.assertIn('"10:14:11.000"', lines[vit])   # at the packet's first line, not at its prompt (11.003)

    def test_mob_names_and_ids_from_our_rows_and_ours_as_comments(self):
        self.assertEqual(self.run_main()[0], 0)
        text = self.draft()
        self.assertIn('["900001"] = "a lesser fire elemental"', text)
        self.assertIn('target = { id = 900001, hp = 97', text)
        self.assertIn("-- ours 10:14:11.000: swarm panic", text)
        self.assertIn("-- TODO (where it was lost): At 10:14:11.000 the panic went north.", text)
        self.assertIn("-- TODO (the change): Take the east door.", text)

    def test_a_scenario_that_exists_is_not_overwritten(self):
        self.assertEqual(self.run_main()[0], 0)
        self.assertEqual(self.run_main()[0], 1)
        self.assertEqual(self.run_main("--force")[0], 0)

    def test_no_raw_text_is_no_draft(self):
        os.remove(self.raw)
        self.assertEqual(self.run_main()[0], 2)


RECORD = """# LEVI wade record | version 4.7.829 | started 2026-12-14 10:13:00 | part 1
10:13:00.000 V bal=1 eq=1 hp=10000 maxhp=10000 mp=8000 maxmp=8000
10:13:00.000 R {"environment":"Nothing","exits":{"e":501},"name":"The hall","num":500}
10:13:00.500 R {"environment":"Urban","exits":{"w":500},"name":"The first ripple","num":499}
10:13:00.600 | GO!
10:13:01.000 R {"environment":"Nothing","exits":{"e":503},"name":"The hall","num":500}
10:13:02.000 R {"details":["indoors"],"environment":"Urban","exits":{"e":504},"name":"A cellar","num":503}
10:13:03.000 R {"environment":"Urban","exits":{"w":503,"e":501},"name":"Ash","num":504}
10:14:00.199 I list []
10:14:00.200 R {"exits":{"w":500,"s":502},"name":"Crater","num":501}
10:14:00.200 +aff asthma
10:14:10.297 I list [{"attrib":"m","id":"900001","name":"a lesser fire elemental"},{"attrib":"md","id":"900002","name":"the corpse of an imp"}]
10:14:10.300 R {"exits":{"n":501},"name":"Rapids","num":502}
10:14:10.310 > queue addclear free garrote 900001
10:14:10.320 > tell Zelphar where are you
10:14:10.330 > setalias lvmove stand/say meet me Zelphar
10:14:10.331 > queue addclear free wt Zelphar meet at the gate
10:14:10.332 > queue addclear free follow Zelphar
10:14:10.333 > setalias lvmove stand/'meet me Zelphar
10:14:10.334 > queue addclear free squad Zelphar run
10:14:10.335 > queue addclear free tells Zelphar hello
10:14:10.336 I add {"attrib":"m","id":"900009","name":"the loyal hound of Zelphar"}
10:14:10.337 I add {"attrib":"m","id":"900010","name":"Zelphar"}
10:14:10.338 I add {"attrib":"m","id":"900011","name":"an elite Quisalis assassin"}
10:14:10.340 > curing predict recklessness
10:14:11.000 V hp=3700 mp=4000
10:14:11.001 | Health lost: 2803 (fire).
10:14:11.001 | Zelphar tells you, "where are you?"
10:14:11.002 | Balance used: 2.8s.
10:14:11.002 | A tentacle shoots up from the ground, wraps itself around you, and drags you back to earth.
10:14:11.003 P
10:14:20.000 V hp=0
"""
WADE = """{"e":"held","t":%d,"b":[["Roll Hide",1],["Savant",1]]}
{"e":"claim","t":%d,"b":"Bloodscent","ok":false}
{"e":"claim","t":%d,"b":"Resourceful","ok":true}
{"e":"status","t":%d,"n":39,"affixes":["Heretical"],"lives":2,"boss":"Ironbeard, the Magnanimous"}
"""


class RawRecord(Fixture):
    """--raw: the draft from the raw wade record."""
    def setUp(self):
        super().setUp()
        self.records = os.path.join(self.tmp.name, "records")
        write(self.records, "2026-12-14_101300_Serpent.log", RECORD)
        at = int(time.mktime((2026, 12, 14, 10, 13, 5, 0, 0, -1)))
        write(self.profile, os.path.join("wades", "2026-12-14_101300_Serpent.jsonl"), WADE % (at, at, at, at))

    def raw_draft(self):
        code, err = self.run_main("--raw", "--records", self.records)
        self.assertEqual(code, 0, err)
        return self.draft()

    def test_rooms_lists_mana_and_the_wade_facts_are_filled_in(self):
        text = self.raw_draft()
        self.assertNotIn("TODO", text)
        self.assertIn('{ 900001, "a lesser fire elemental" }', text)
        self.assertIn("room = 502", text)
        self.assertIn("mp = 4000", text)
        self.assertIn('boons = { "Roll Hide", "Savant", "Resourceful" }', text)  # not the claim that the game did not confirm
        self.assertIn('affixes = { "Heretical" }', text)
        self.assertIn("lives = 2", text)
        self.assertIn('predict = "recklessness"', text)
        self.assertIn('line = "Balance used: 2.8s."', text)
        self.assertIn('line = "A tentacle shoots up', text)

    def test_the_rooms_with_an_open_sky_are_those_of_this_ripple_with_no_roof(self):
        text = self.raw_draft()
        self.assertIn("sky = { 504 }", text)                      # not the cellar, not the hall, not a room of the ripple before the GO!
        self.assertNotIn('env = "Nothing"', text)                 # the window starts in Ash, 504

    def test_the_hall_says_its_environment(self):
        code, err = self.run_main("--raw", "--records", self.records, "--from", "10:13:01.500")
        self.assertEqual(code, 0, err)
        text = self.draft()
        self.assertIn('    env = "Nothing",\n', text)             # the room at the start of the window
        self.assertNotIn("sky =", text)

    def test_no_word_to_or_from_a_player_reaches_the_draft(self):
        text = self.raw_draft()
        self.assertIn("ours: queue addclear free garrote 900001", text)
        self.assertIn("ours: queue addclear free ? ?", text)
        for word in ("Zelphar", "meet", "where are you", "tells", "gate", "hello", "squad"):
            self.assertNotIn(word, text)

    def test_a_name_with_a_capital_is_a_denizen_only_when_it_was_measured(self):
        text = self.raw_draft()
        self.assertIn('900011, "an elite Quisalis assassin"', text)
        self.assertIn('900009, "a denizen"', text)
        self.assertIn('900010, "a denizen"', text)

    def test_a_window_that_starts_before_the_record_is_no_draft(self):
        code, err = self.run_main("--raw", "--records", self.records, "--from", "10:12:00")
        self.assertEqual(code, 2)
        self.assertIn("give --from", err)

    def test_the_list_stands_before_its_room(self):
        text = self.raw_draft()
        self.assertLess(text.index('{ 900001, "a lesser fire elemental" }'), text.index("room = 502"))

    def test_a_death_with_no_record_is_no_draft(self):
        self.assertEqual(self.run_main("--raw", "--records", os.path.join(self.tmp.name, "empty"))[0], 2)

    def test_a_walk_back_and_forth_is_kept_short(self):
        there, back = (501, "east", {}), (500, "west", {})
        walked = [(500, None, {})] + [there, back] * 6
        self.assertLess(len(dr.short_walk(walked)), 8)


if __name__ == "__main__":
    unittest.main()
