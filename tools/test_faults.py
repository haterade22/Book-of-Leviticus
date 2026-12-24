"""The fault detectors, the flag pickup, the hand-off and the weekly check of the wade analysis (tools/wade_faults.py).

Run: python -B tools/test_faults.py

The line shapes are the real ones of the decision log
`<profile>/decisions/2026-12-14_075051_Serpent.log` (the header, the `E (MNEM): [explore] ...` echoes, the `E [Armour]: ...` echoes and
`D <n> <sys> | ... | facts ... room=<id> ...` rows) and of the wade database (tools/wade_db.py SCHEMA).
"""
import os as _os
_os.environ["LEVI_NEWS_OFF"] = "1"      # tools/news_watch.py: these tests run wade_report.main("auto"), which must never call the game's API
_os.environ["LEVI_TOOLS_UPDATED"] = "1"  # wade_report.self_update: nor may they fetch and fast-forward the checkout that they run in
import os
import sqlite3
import sys
import tempfile
import time
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ["LEVI_WADE_SHARED"] = os.path.join(tempfile.gettempdir(), "no-shared-records-lv")     # wade_raw.shared_folder: never the real one
import check_processes as cp
import wade_db
import wade_death
import wade_faults as wf
import wade_report

T0 = time.mktime((2026, 12, 14, 7, 50, 51, 0, 0, -1))            # the start of the log of 2026-12-14
HEADER = "# LEVI decision log | version 4.7.657 | started 2026-12-14 07:50:51 | class Serpent"
EXPLORE_ON = "(MNEM): [explore] ON -- sweeping the 4x4, clearing to the boon screen (patrols for the boss on boss ripples). (mnem explore off to stop)"
MOVE = "(MNEM): [explore] room clear -> moving n."
SWAP = "[Armour]: Basher disabled -- swapping to 'pvp'"
D_BASHER = "basher | pick bite: a venom boon makes the venom the damage | facts hp=100 mp=99 eq=1 bal=1 den=3 tgt=Penwize room=%s shield=0 prone=0 class=Serpent"


def slurp(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def clock(sec):
    t = time.localtime(T0 + sec)
    return "%02d:%02d:%02d.%03d" % (t.tm_hour, t.tm_min, t.tm_sec, int(round((sec % 1) * 1000)) % 1000)


def logfile(folder, rows, name="2026-12-14_075051_Serpent.log"):
    """rows: (seconds after T0, "D"|"E", text). A real header first."""
    path = os.path.join(folder, name)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(HEADER + "\n# rows: D record, R repeat run, E echo, e echo repeat run, # note.\n")
        for i, (sec, kind, text) in enumerate(rows):
            f.write("%s %s %s\n" % (clock(sec), kind, ("%d " % (i + 1) + text) if kind == "D" else text))
    return path


def ctx(deaths=()):
    # wade 1: T0 .. T0+1 h; ripple 1 from +10 s to +310 s, ripple 2 from +310 s to +610 s
    return wf.Ctx([(1, T0, T0 + 3600)], [(1, 1, T0 + 10, T0 + 310, 1), (1, 2, T0 + 310, T0 + 610, 1)], list(deaths))


def events(folder, rows):
    return wf.read_events([logfile(folder, rows)])


def database(folder, claims=0, offers=0, ripples=(), started=T0, ended=None, wade=1, cls="Serpent", reason=None):
    """The real schema; one wade of the log; `ripples`: (n, sec, combat, done)."""
    path = os.path.join(folder, "wades.db")
    con = sqlite3.connect(path)
    con.executescript(wade_db.SCHEMA)
    con.execute("insert into wades(id, source, class, started, ended, version, deaths, last_ripple, end_reason) values (?, 'log', ?, ?, ?, '4.7.665', 0, ?, ?)",
                (wade, cls, started, ended if ended is not None else started + 3600, len(ripples), reason))
    for i in range(claims):
        con.execute("insert into boons(wade, ripple, boon, how) values (?, 1, 'x', 'claim')", (wade,))
    for i in range(offers):
        con.execute("insert into offers(wade, ripple, screen, boon, taken) values (?, 1, 1, 'x', 0)", (wade,))
    for n, sec, combat, done in ripples:
        con.execute("insert into ripples(wade, ripple, started, sec, combat, done) values (?, ?, ?, ?, ?, ?)", (wade, n, started + n * 100, sec, combat, done))
    con.commit()
    con.close()
    return path


class Detectors(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.d = self.tmp.name

    def tearDown(self):
        self.tmp.cleanup()

    # a. the boon screen
    def test_boon_screen_missed(self):
        bad = wf.detect_boon_screens(database(self.d, claims=3, offers=0), T0 - 1, T0 + 4000)
        self.assertEqual([f["kind"] for f in bad], ["boon-screen"])
        self.assertTrue(bad[0]["id"].endswith("_boon-screen"))
        os.remove(os.path.join(self.d, "wades.db"))
        self.assertEqual(wf.detect_boon_screens(database(self.d, claims=3, offers=5), T0 - 1, T0 + 4000), [], "offers were recorded")
        os.remove(os.path.join(self.d, "wades.db"))
        self.assertEqual(wf.detect_boon_screens(database(self.d, claims=0, offers=0), T0 - 1, T0 + 4000), [], "no claim, no miss")
        os.remove(os.path.join(self.d, "wades.db"))
        self.assertEqual(wf.detect_boon_screens(database(self.d, claims=1, offers=0, ended=T0 + 120), T0 - 1, T0 + 4000), [],
                         "a wade of 2 minutes can hold a claim before its first screen")

    # b. the explorer stopped mid-ripple
    def test_explorer_stop_mid_ripple(self):
        ev = events(self.d, [(20, "E", EXPLORE_ON), (100, "E", "(MNEM): [explore] off (grid lost)."), (102, "E", EXPLORE_ON)])
        found = wf.detect_explorer_stops(ev, ctx(), T0)
        self.assertEqual(len(found), 1)
        self.assertIn("(grid lost)", found[0]["title"])
        self.assertIn("switched on again", found[0]["title"])
        self.assertTrue(found[0]["evidence"][0]["path"].endswith("2026-12-14_075051_Serpent.log"))
        self.assertGreater(found[0]["evidence"][0]["line"], 2)

    def test_explorer_stop_that_is_normal(self):
        ev = events(self.d, [(20, "E", EXPLORE_ON), (100, "E", "(MNEM): [explore] off (nowhere left to patrol).")])
        self.assertEqual(wf.detect_explorer_stops(ev, ctx(), T0), [], "the normal end of a sweep")
        ev = events(self.d, [(100, "E", "(MNEM): [explore] off (stopped).")])
        self.assertEqual(wf.detect_explorer_stops(ev, ctx(), T0), [], "the maintainer's own stop")
        ev = events(self.d, [(308, "E", "(MNEM): [explore] off (grid lost).")])
        self.assertEqual(wf.detect_explorer_stops(ev, ctx(), T0), [], "within 3 s of the end of its ripple")
        ev = events(self.d, [(100, "E", "(MNEM): [explore] off (grid lost).")])
        self.assertEqual(wf.detect_explorer_stops(ev, ctx(deaths=[T0 + 130]), T0), [], "a death 30 s later explains it")
        ev = events(self.d, [(700, "E", "(MNEM): [explore] off (grid lost).")])
        self.assertEqual(wf.detect_explorer_stops(ev, ctx(), T0), [], "after the last ripple of the wade")

    # c. a move by hand with the explorer on
    def hand_rows(self, explained):
        rows = [(5, "E", EXPLORE_ON)]
        for k, (sec, room) in enumerate([(20, "100"), (22, "101"), (30, "102"), (38, "103")]):
            if explained and sec > 20:
                rows.append((sec - 1, "E", MOVE))
            rows.append((sec, "D", D_BASHER % room))
        return rows

    def test_hand_moves(self):
        found = wf.detect_hand_moves(events(self.d, self.hand_rows(False)), ctx(), T0)
        self.assertEqual(len(found), 1)
        self.assertIn("3 room changes", found[0]["title"])
        self.assertEqual(found[0]["kind"], "hand-move")

    def test_moves_that_the_explorer_made_are_no_fault(self):
        self.assertEqual(wf.detect_hand_moves(events(self.d, self.hand_rows(True)), ctx(), T0), [])

    def test_hand_moves_need_the_explorer_and_three(self):
        rows = [r for r in self.hand_rows(False) if r[1] != "E"]
        self.assertEqual(wf.detect_hand_moves(events(self.d, rows), ctx(), T0), [], "the explorer is off")
        two = self.hand_rows(False)[:4]
        self.assertEqual(wf.detect_hand_moves(events(self.d, two), ctx(), T0), [], "two changes are not a cluster")
        swarm = [(5, "E", EXPLORE_ON)]
        for sec, room in [(20, "100"), (22, "101"), (30, "102"), (38, "103")]:
            if sec > 20:
                swarm.append((sec - 1, "D", "swarm | pick pull | facts hp=100 room=%s" % room))
            swarm.append((sec, "D", D_BASHER % room))
        self.assertEqual(len(wf.detect_hand_moves(events(self.d, self.hand_rows(False)), ctx(), T0)), 1, "the control without the swarm rows")
        self.assertEqual(wf.detect_hand_moves(events(self.d, swarm), ctx(), T0), [], "a swarm row explains each move")

    def test_a_new_ripple_is_no_hand_move(self):
        rows = [(5, "E", EXPLORE_ON), (300, "E", "(((((((((((((((((((( BALANCE: 2.739 ))))))))))))))))))))"), (305, "D", D_BASHER % "100"), (311, "D", D_BASHER % "101"),
                (312, "D", D_BASHER % "102"), (319, "D", D_BASHER % "103"), (326, "D", D_BASHER % "104")]
        self.assertEqual(len(wf.detect_hand_moves(events(self.d, rows), ctx(), T0)), 1, "the control: 3 changes after the ripple start")
        rows = [(5, "E", EXPLORE_ON), (300, "E", "(((((((((((((((((((( BALANCE: 2.739 ))))))))))))))))))))"), (305, "D", D_BASHER % "100"), (311, "D", D_BASHER % "101"), (312, "D", D_BASHER % "102"), (319, "D", D_BASHER % "103")]
        self.assertEqual(wf.detect_hand_moves(events(self.d, rows), ctx(), T0), [], "311 is the new ripple's first room: 2 changes are left")

    # d. an armour swap in the tower
    def test_armour_swap_in_the_tower(self):
        ev = events(self.d, [(100, "E", "(LEVI): Still in Mnemosyne -- holding the bash curing set through the basher stop."), (100.1, "E", SWAP), (100.2, "E", SWAP)])
        found = wf.detect_armour_swaps(ev, ctx(), T0)
        self.assertEqual(len(found), 1, "the double line of one swap is one fault")
        self.assertIn("pvp", found[0]["title"])

    def test_no_armour_swap_outside_the_tower_or_held(self):
        self.assertEqual(wf.detect_armour_swaps(events(self.d, [(3700, "E", SWAP)]), ctx(), T0), [], "after the wade")
        self.assertEqual(wf.detect_armour_swaps(events(self.d, [(3598, "E", SWAP)]), ctx(), T0), [], "the last 5 s of the wade")
        held = "[Armour]: Basher off in Mnemosyne -- keeping the bash armour; 'pvp' when we leave the tower."
        self.assertEqual(wf.detect_armour_swaps(events(self.d, [(100, "E", held)]), ctx(), T0), [], "v4.7.665: held in the tower")

    # e. downtime
    def test_downtime(self):
        old = database(self.d, ripples=[(n, 100, 60, 1) for n in range(1, 31)], started=T0 - 3 * 86400, ended=T0 - 3 * 86400 + 3000)
        con = sqlite3.connect(old)
        con.execute("insert into wades(id, source, class, started, ended, version, deaths, last_ripple) values (2, 'log', 'Serpent', ?, ?, '4.7.665', 0, 8)", (T0, T0 + 3600))
        for n in range(1, 9):
            con.execute("insert into ripples(wade, ripple, started, sec, combat, done) values (2, ?, ?, 200, 60, 1)", (n, T0 + n * 100))
        con.commit()
        con.close()
        found = wf.detect_downtime(old, T0 - 1, T0 + 7200)
        self.assertEqual([f["kind"] for f in found], ["downtime"])
        self.assertTrue(found[0]["inferred"])
        self.assertIn("INFERRED", found[0]["title"])
        self.assertIn("+250%", found[0]["title"])        # 140 s against 40 s

    def test_no_downtime_fault_for_a_normal_wade_or_a_thin_baseline(self):
        db = database(self.d, ripples=[(n, 100, 60, 1) for n in range(1, 31)], started=T0 - 3 * 86400, ended=T0 - 3 * 86400 + 3000)
        con = sqlite3.connect(db)
        con.execute("insert into wades(id, source, class, started, ended, version, deaths, last_ripple) values (2, 'log', 'Serpent', ?, ?, '4.7.665', 0, 8)", (T0, T0 + 3600))
        for n in range(1, 9):
            con.execute("insert into ripples(wade, ripple, started, sec, combat, done) values (2, ?, ?, 120, 60, 1)", (n, T0 + n * 100))
        con.commit()
        con.close()
        self.assertEqual(wf.detect_downtime(db, T0 - 1, T0 + 7200), [], "60 s against 40 s is +50%, not more")
        con = sqlite3.connect(db)
        con.execute("delete from ripples where wade = 1 and ripple > 10")
        con.execute("update ripples set sec = 300 where wade = 2")
        con.commit()
        con.close()
        self.assertEqual(wf.detect_downtime(db, T0 - 1, T0 + 7200), [], "10 baseline ripples are too few")

    # the review of 2026-12-14 (Gemini), each confirmed at its line
    def test_a_stall_is_the_explorer_on_and_nothing_for_180_s(self):
        rows = [(20, "E", EXPLORE_ON), (25, "D", D_BASHER % "100"), (230, "D", D_BASHER % "100")]
        found = wf.detect_explorer_stalls(events(self.d, rows), ctx(), T0)
        self.assertEqual([f["kind"] for f in found], ["explorer-stall"])
        self.assertTrue(found[0]["inferred"])
        self.assertEqual(found[0]["id"][:10], "2026-12-14")

    def test_no_stall_for_a_gap_a_pause_the_maintainers_stop_or_the_ripple_end(self):
        gap = lambda a, b: [(a - 5, "E", EXPLORE_ON), (a, "D", D_BASHER % "100"), (b, "D", D_BASHER % "100")]
        self.assertEqual(wf.detect_explorer_stalls(events(self.d, gap(25, 150)), ctx(), T0), [], "125 s: the longest normal gaps are 162 s")
        self.assertEqual(wf.detect_explorer_stalls(events(self.d, gap(200, 400)), ctx(), T0), [], "the ripple ends before the 180 s are over")
        off = [(20, "E", EXPLORE_ON), (25, "D", D_BASHER % "100"), (30, "E", "(MNEM): [explore] off (stopped)."), (230, "D", D_BASHER % "100")]
        self.assertEqual(wf.detect_explorer_stalls(events(self.d, off), ctx(), T0), [], "the maintainer switched it off")
        mover = [(20, "E", EXPLORE_ON), (25, "D", D_BASHER % "100"), (130, "E", MOVE), (230, "D", D_BASHER % "100")]
        self.assertEqual(wf.detect_explorer_stalls(events(self.d, mover), ctx(), T0), [], "a move echo is activity")
        dead = wf.detect_explorer_stalls(events(self.d, gap(25, 230)), ctx(deaths=[T0 + 100]), T0)
        self.assertEqual(dead, [], "a death in the gap explains it")

    def test_a_refusal_does_not_explain_a_move_and_an_e_row_does(self):
        lava = [(5, "E", EXPLORE_ON), (19, "E", "(MNEM): [explore] LAVA -- not moving: the room ahead is lava.")]
        rows = lava + [r for r in self.hand_rows(False) if r[1] == "D"]
        self.assertEqual(len(wf.detect_hand_moves(events(self.d, rows), ctx(), T0)), 1, "a lava refusal is no move")
        rep = [(5, "E", EXPLORE_ON), (6, "E", MOVE)]
        for sec, room in [(20, "100"), (22, "101"), (30, "102"), (38, "103")]:
            if sec > 20:
                rep.append((sec - 3, "e", "x4 3.0s"))          # the same echo again, as 034 writes a repeat
            rep.append((sec, "D", D_BASHER % room))
        self.assertEqual(wf.detect_hand_moves(events(self.d, rep), ctx(), T0), [], "the `e x4` row repeats the move echo before it")

    def test_the_explorer_state_is_reset_by_a_new_log_and_by_silent_echoes(self):
        rows = [r for r in self.hand_rows(False) if r[1] == "D"]
        other = logfile(self.d, [(5, "E", EXPLORE_ON)], name="2026-12-14_070000_Serpent.log")
        both = wf.read_events([other, logfile(self.d, rows)])
        self.assertEqual(wf.detect_hand_moves(both, ctx(), T0), [], "the old log's `ON` does not carry into the new one")
        silent = [(5, "E", EXPLORE_ON), (20, "D", D_BASHER % "100"), (90, "D", D_BASHER % "101"), (95, "D", D_BASHER % "102"),
                  (100, "D", D_BASHER % "103"), (105, "D", D_BASHER % "104")]
        self.assertEqual(wf.detect_hand_moves(events(self.d, silent), ctx(), T0), [], "no E row for 60+ s: the echo log has stopped")

    def test_a_cluster_has_one_id_whatever_the_window(self):
        ev = events(self.d, self.hand_rows(False))
        first = wf.detect_hand_moves(ev, ctx(), T0)[0]
        again = wf.detect_hand_moves(ev, ctx(), T0 + 25)          # `since` falls between its moves
        self.assertEqual([f["id"] for f in again], [], "it began before `since`: not new")
        self.assertEqual(wf.detect_hand_moves(ev, ctx(), T0)[0]["id"], first["id"])

    def test_a_downtime_fault_waits_for_the_end_of_the_wade_and_compares_a_class(self):
        def build(reason, cls):
            os.path.exists(os.path.join(self.d, "wades.db")) and os.remove(os.path.join(self.d, "wades.db"))
            db = database(self.d, ripples=[(n, 100, 60, 1) for n in range(1, 31)], started=T0 - 3 * 86400, ended=T0 - 3 * 86400 + 3000)
            con = sqlite3.connect(db)
            con.execute("insert into wades(id, source, class, started, ended, version, deaths, last_ripple, end_reason) values (2, 'log', ?, ?, ?, 'x', 0, 8, ?)",
                        (cls, T0, T0 + 3600, reason))
            for n in range(1, 9):
                con.execute("insert into ripples(wade, ripple, started, sec, combat, done) values (2, ?, ?, 200, 60, 1)", (n, T0 + n * 100))
            con.commit()
            con.close()
            return db
        self.assertEqual(len(wf.detect_downtime(build("died", "Serpent"), T0 - 1, T0 + 7200)), 1, "the control")
        self.assertEqual(wf.detect_downtime(build("open", "Serpent"), T0 - 1, T0 + 7200), [], "an open wade is not finished: its `ended` moves at every row")
        self.assertEqual(wf.detect_downtime(build("died", "Magi"), T0 - 1, T0 + 7200), [], "no Magi baseline: another class is no baseline")

    def test_an_armour_swap_while_paused_outside_is_no_fault(self):
        paused = wf.Ctx([(1, T0, T0 + 4000)], [(1, 1, T0 + 10, T0 + 310, 1), (1, 2, T0 + 2000, T0 + 2300, 1)], [])
        self.assertEqual(wf.detect_armour_swaps(events(self.d, [(1000, "E", SWAP)]), paused, T0), [], "a gap of 28 minutes between two ripples is a pause")
        near = wf.Ctx([(1, T0, T0 + 4000)], [(1, 1, T0 + 10, T0 + 310, 1), (1, 2, T0 + 400, T0 + 700, 1)], [])
        self.assertEqual(len(wf.detect_armour_swaps(events(self.d, [(350, "E", SWAP)]), near, T0)), 1, "the boon screen between two ripples is the tower")

    def test_the_boon_screen_counts_claims_of_the_boons_table(self):
        con = sqlite3.connect(database(self.d, claims=0, offers=0))
        con.execute("insert into claim_pools(wade, ripple, t, boon) values (1, 1, ?, 'combo grant')", (T0,))
        con.execute("insert into boons(wade, ripple, boon, how) values (1, 1, 'a combo', 'combo')")
        con.commit()
        con.close()
        self.assertEqual(wf.detect_boon_screens(os.path.join(self.d, "wades.db"), T0 - 1, T0 + 4000), [], "a combo grant has no screen")


FLAG = """LEVI FLAG v1
time: 2026-12-14 11:30:02
epoch: 1797265802
version: 4.7.670
note: walked the lava by hand again
room: 69528
vitals: hp=71 mp=99
mnem: ripple 12, explorer on
class: Serpent
affs: prone, asthma
decisions: 4167 basher
--- last 200 lines ---
(MNEM): [explore] room clear -> moving n.
You walk into the lava.
"""


class Flags(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.profile, self.out = os.path.join(self.tmp.name, "profile"), os.path.join(self.tmp.name, "out")
        os.makedirs(os.path.join(self.profile, "wades", "flags"))
        os.makedirs(self.out)
        self.path = os.path.join(self.profile, "wades", "flags", "2026-12-14_113002.txt")
        with open(self.path, "w", encoding="utf-8", newline="\n") as f:
            f.write(FLAG)
        self.now = os.path.getmtime(self.path) + 60

    def tearDown(self):
        self.tmp.cleanup()

    def test_the_parser_reads_the_literal_format(self):
        p = wf.parse_flag(FLAG)
        self.assertEqual(p["note"], "walked the lava by hand again")
        self.assertEqual(p["header"]["version"], "4.7.670")
        self.assertEqual(p["header"]["time"], "2026-12-14 11:30:02", "a value with colons is whole")
        self.assertEqual(p["lines"], ["(MNEM): [explore] room clear -> moving n.", "You walk into the lava."])
        self.assertIsNone(wf.parse_flag("LEVI FLAG v2\nnote: x\n"))
        self.assertIsNone(wf.parse_flag(""))

    def test_a_flag_is_a_record_once(self):
        self.assertEqual(wf.pickup_flags(self.profile, self.out, self.now), ["2026-12-14_113002_flag"])
        rec = os.path.join(self.out, "faults", "2026-12-14_113002_flag.md")
        text = slurp(rec)
        self.assertIn("walked the lava by hand again", text)
        self.assertIn("| version | 4.7.670 |", text)
        self.assertIn("You walk into the lava.", text)
        self.assertIn("always a fault", text)
        self.assertEqual(wf.pickup_flags(self.profile, self.out, self.now), [], "the second run reads nothing")
        os.remove(rec)
        self.assertEqual(wf.pickup_flags(self.profile, self.out, self.now), [], "a deleted record does not come back: the state remembers")

    def test_a_flag_is_a_fault_even_when_the_detectors_are_off(self):
        wade_death.state_set(self.out, faults="off")
        self.assertEqual(wf.pickup_flags(self.profile, self.out, self.now), ["2026-12-14_113002_flag"])

    def test_the_task_run_picks_up_a_flag_when_nothing_else_is_due(self):
        wade_death.state_set(self.out, report_at=time.time(), handoff_baseline=1)
        os.utime(self.path, (time.time() - 100, time.time() - 100))
        with mock.patch.object(wf, "post", return_value=(True, "ok")) as post:
            self.assertEqual(wade_report.main(["auto", "--profile", self.profile, "--out", self.out]), 0)
        self.assertTrue(os.path.exists(os.path.join(self.out, "faults", "2026-12-14_113002_flag.md")))
        self.assertEqual(post.call_count, 1, "the hand-off posts it")
        self.assertIn("walked the lava by hand again", post.call_args[0][0])
        self.assertIn("Evidence:", post.call_args[0][0])

    def test_a_flag_still_written_waits(self):
        self.assertEqual(wf.pickup_flags(self.profile, self.out, os.path.getmtime(self.path) + 2), [])

    def test_a_flag_in_an_unknown_format_is_still_a_record(self):
        with open(self.path, "w", encoding="utf-8") as f:
            f.write("something else\nnote: x\n")
        self.assertEqual(len(wf.pickup_flags(self.profile, self.out, time.time() + 100)), 1)
        self.assertIn("unknown format", slurp(os.path.join(self.out, "faults", "2026-12-14_113002_flag.md")))


class Handoff(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.out = self.tmp.name
        wade_death.state_set(self.out, handoff_baseline=1)
        os.makedirs(os.path.join(self.out, "faults"))
        with open(os.path.join(self.out, "faults", "2026-12-14_100724_explorer-stop.md"), "w", encoding="utf-8") as f:
            f.write("# Fault x\n\nsummary: the explorer stopped (stopped) in ripple 28 and it failed to start\n")

    def tearDown(self):
        self.tmp.cleanup()

    def test_one_post_for_each_fault_with_evidence_and_no_flagged_word(self):
        sent = []
        poster = lambda text: (sent.append(text) or (True, "ok"))
        self.assertEqual(wf.handoff(self.out, 1000, poster), ["2026-12-14_100724_explorer-stop"])
        self.assertEqual(wf.handoff(self.out, 2000, poster), [], "the sent-list keeps it from a second post")
        self.assertEqual(len(sent), 1)
        self.assertIn("Evidence:", sent[0])
        self.assertIn("2026-12-14_100724_explorer-stop.md", sent[0])
        self.assertNotRegex(sent[0].lower(), r"\bfail")
        self.assertTrue(wade_death.state_load(self.out)["posted"]["2026-12-14_100724_explorer-stop"]["ok"])

    def test_a_refused_post_is_tried_three_times(self):
        calls = []
        refuse = lambda text: (calls.append(1) or (False, "mailbox gone"))
        for n in range(5):
            wf.handoff(self.out, 1000 + n, refuse)
        self.assertEqual(len(calls), 3, "bounded")
        row = wade_death.state_load(self.out)["posted"]["2026-12-14_100724_explorer-stop"]
        self.assertEqual((row["ok"], row["tries"]), (False, 3))
        self.assertEqual(cp.judge_handoff(wade_death.state_load(self.out), {"2026-12-14_100724_explorer-stop": 0}, 5000)[0], "FAIL")

    def test_a_retry_succeeds_and_stays_posted(self):
        answers = iter([(False, "busy"), (True, "ok")])
        self.assertEqual(wf.handoff(self.out, 1000, lambda t: next(answers)), [])
        self.assertEqual(len(wf.handoff(self.out, 2000, lambda t: next(answers))), 1)
        self.assertEqual(wade_death.state_load(self.out)["posted"]["2026-12-14_100724_explorer-stop"]["tries"], 2)

    def test_a_ready_death_fix_is_posted_once_and_an_old_one_is_not(self):
        wade_death.state_set(self.out, deaths={"2026-12-14_103908": {"fix": "ready", "branch": "death/2026-12-14_103908", "title": "no icewall"}},
                             handoff_baseline=None)
        sent = []
        wf.handoff(self.out, 1000, lambda t: (sent.append(t) or (True, "")))
        self.assertTrue(all("death/2026-12-14_103908" not in t for t in sent), "ready before the hand-off was installed: not posted")
        wade_death.state_set(self.out, deaths={"2026-12-14_103908": {"fix": "ready", "branch": "death/2026-12-14_103908", "title": "no icewall"},
                                               "2026-12-14_120000": {"fix": "ready", "branch": "death/2026-12-14_120000", "title": "a new one"}})
        wf.handoff(self.out, 2000, lambda t: (sent.append(t) or (True, "")))
        wf.handoff(self.out, 3000, lambda t: (sent.append(t) or (True, "")))
        self.assertEqual([t for t in sent if "death/2026-12-14_120000" in t].__len__(), 1)
        self.assertIn("Evidence:", [t for t in sent if "death/2026-12-14_120000" in t][0])

    def test_the_mailbox_call_is_the_documented_one(self):
        with mock.patch.object(wf.subprocess, "run") as run:
            run.return_value = mock.Mock(returncode=0, stdout="posted", stderr="")
            self.assertEqual(wf.post("FAULT: x Evidence: y"), (True, "posted"))
        cmd = run.call_args[0][0]
        for part in (wf.MAILBOX, "post", "--from", "LEVI wade analysis", "--to", "PM Achaea", "--type", "--text", "FAULT: x Evidence: y"):
            self.assertIn(part, cmd)
        with mock.patch.object(wf.subprocess, "run", side_effect=OSError("no python")):
            self.assertEqual(wf.post("x"), (False, "no python"))


class Races(unittest.TestCase):
    """The state file: a failed read stops the run, writes never share a file, the lock covers the commands, the baseline covers history."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.out = self.tmp.name

    def tearDown(self):
        self.tmp.cleanup()

    def test_a_state_that_cannot_be_read_is_an_error_and_a_missing_one_is_empty(self):
        self.assertEqual(wade_death.state_load(self.out), {})
        with open(os.path.join(self.out, "state.json"), "w", encoding="utf-8") as f:
            f.write('{"posted": {"a": ')
        with mock.patch.object(wade_death.time, "sleep"):
            with self.assertRaises(wade_death.StateError):
                wade_death.state_load(self.out)
            with self.assertRaises(wade_death.StateError):
                wade_death.state_set(self.out, faults="on")              # it never writes {} over the sent-list
        self.assertIn('"posted"', slurp(os.path.join(self.out, "state.json")))

    def test_a_torn_read_is_tried_again(self):
        path = os.path.join(self.out, "state.json")
        wade_death.write_file(path, '{"faults": "on"}')
        real, calls = wade_death.json.load, []

        def flaky(f):
            calls.append(1)
            if len(calls) < 3:
                raise ValueError("torn")
            return real(f)
        with mock.patch.object(wade_death.json, "load", flaky), mock.patch.object(wade_death.time, "sleep"):
            self.assertEqual(wade_death.state_load(self.out), {"faults": "on"})

    def test_each_write_has_its_own_temp_file(self):
        names = []
        real = os.replace
        with mock.patch.object(wade_death.os, "replace", lambda a, b: (names.append(a), real(a, b))):
            wade_death.write_file(os.path.join(self.out, "x.json"), "1")
            wade_death.write_file(os.path.join(self.out, "x.json"), "2")
        self.assertEqual(len(set(names)), 2)

    def test_the_commands_wait_for_the_lock_of_the_task(self):
        with wade_report.Lock(self.out):
            for argv in (["faults", "on"], ["fixes", "off"], ["reviews", "off"]):
                with self.assertRaises(SystemExit):
                    with mock.patch.object(wade_report.wade_db, "find_profile", return_value=self.out):
                        wade_report.main(argv + ["--out", self.out])
        self.assertEqual(wade_death.state_load(self.out), {}, "nothing was written under the task's lock")

    def test_a_lost_state_does_not_post_the_history_again(self):
        os.makedirs(os.path.join(self.out, "faults"))
        wade_death.write_file(os.path.join(self.out, "faults", "2026-12-14_100724_hand-move.md"), "# Fault\n\nsummary: old\n")
        sent = []
        self.assertEqual(wf.handoff(self.out, 1000, lambda t: (sent.append(t) or (True, ""))), [])
        self.assertEqual(sent, [], "the record was there before the baseline")
        wade_death.write_file(os.path.join(self.out, "faults", "2026-12-14_110000_hand-move.md"), "# Fault\n\nsummary: new\n")
        self.assertEqual(len(wf.handoff(self.out, 2000, lambda t: (sent.append(t) or (True, "")))), 1, "a record after the baseline is posted")
        self.assertIn("mode report", sent[0])

    def test_a_flag_that_comes_before_the_first_hand_off_is_still_posted(self):
        profile = os.path.join(self.out, "profile")
        os.makedirs(os.path.join(profile, "wades", "flags"))
        path = os.path.join(profile, "wades", "flags", "2026-12-14_113002.txt")
        wade_death.write_file(path, FLAG)
        os.utime(path, (1000, 1000))
        sent = []
        with mock.patch.object(wf, "post", lambda t: (sent.append(t) or (True, ""))):
            wf.light(profile, self.out, 5000)
        self.assertEqual(len(sent), 1)
        self.assertIn("flag", sent[0])

    def test_a_bad_flag_name_does_not_stop_the_pickup(self):
        profile = os.path.join(self.out, "profile")
        os.makedirs(os.path.join(profile, "wades", "flags"))
        for name in ("1969-01-01_000000.txt", "2026-12-14_113002.txt"):
            path = os.path.join(profile, "wades", "flags", name)
            wade_death.write_file(path, FLAG)
            os.utime(path, (1000, 1000))
        self.assertEqual(len(wf.pickup_flags(profile, self.out, 5000)), 2)

    def test_the_cap_drops_for_good_and_a_stale_window_writes_nothing_twice(self):
        profile = os.path.join(self.out, "profile")
        os.makedirs(os.path.join(profile, "decisions"))
        rows = []
        for k in range(8):
            rows += [(105 + k * 30, "E", SWAP)]
        logfile(os.path.join(profile, "decisions"), rows)
        db = database(self.out, ripples=[(1, 100, 60, 1), (2, 100, 60, 1), (3, 100, 60, 1)])
        wade_death.state_set(self.out, faults_since=T0 - 1)
        first = wf.scan(profile, self.out, db, T0 + 700)
        self.assertEqual(len(first), wf.PER_KIND_RUN)
        self.assertEqual(wf.scan(profile, self.out, db, T0 + 1000), [], "the dropped ones are in the seen-set: not written by the next run")
        self.assertEqual(len(os.listdir(os.path.join(self.out, "faults"))), wf.PER_KIND_RUN)

    def test_a_fault_row_makes_no_fix_unless_the_setting_is_on(self):
        rows = {"fault_x": {"fix": "wanted"}, "2026-12-14_103908": {"fix": "wanted"}}
        self.assertEqual(sorted(wade_death.fix_rows({"deaths": rows})), ["2026-12-14_103908"], "report: only the death")
        self.assertEqual(sorted(wade_death.fix_rows({"deaths": rows, "faults": "on"})), ["2026-12-14_103908", "fault_x"])
        self.assertEqual(sorted(wade_death.fix_rows({"deaths": rows, "faults": "off"})), ["2026-12-14_103908"], "back to off: the queued fault row waits")

    def test_a_fix_for_a_flag_is_not_given_the_console_lines(self):
        profile = os.path.join(self.out, "profile")
        os.makedirs(os.path.join(profile, "wades", "flags"))
        path = os.path.join(profile, "wades", "flags", "2026-12-14_113002.txt")
        wade_death.write_file(path, FLAG)
        os.utime(path, (1000, 1000))
        wade_death.state_set(self.out, faults="on", handoff_baseline=1)
        wf.pickup_flags(profile, self.out, 5000)
        row = wade_death.state_load(self.out)["deaths"]["fault_2026-12-14_113002_flag"]
        self.assertEqual(row["fix"], "wanted")
        self.assertNotIn("You walk into the lava.", slurp(row["log"]))
        self.assertIn("walked the lava by hand again", slurp(row["log"]))
        self.assertIn("You walk into the lava.", slurp(os.path.join(self.out, "faults", "2026-12-14_113002_flag.md")), "the maintainer's own record keeps them")


class Gate(unittest.TestCase):
    """The setting: report writes the record and starts no fix; on makes it a row that says fix wanted; off runs no detector."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.out = os.path.join(self.tmp.name, "out")
        self.profile = os.path.join(self.tmp.name, "profile")
        os.makedirs(os.path.join(self.profile, "decisions"))
        os.makedirs(self.out)
        self.db = database(self.out, claims=2, offers=0)
        os.utime(self.db)

    def tearDown(self):
        self.tmp.cleanup()

    def scan(self, **state):
        wade_death.state_set(self.out, faults_since=T0 - 1, **state)
        return wf.scan(self.profile, self.out, self.db, T0 + 4000)

    def test_report_is_the_default_and_starts_no_fix(self):
        new = self.scan()
        self.assertEqual([f["kind"] for f in new], ["boon-screen"])
        self.assertTrue(os.path.exists(os.path.join(self.out, "faults", new[0]["id"] + ".md")))
        self.assertIn("report-only", slurp(os.path.join(self.out, "faults", new[0]["id"] + ".md")))
        self.assertEqual(wade_death.state_load(self.out).get("deaths") or {}, {}, "no row that wants a fix")
        self.assertEqual(self.scan(), [], "once: the record exists")

    def test_on_makes_the_fault_a_fix_wanted_row(self):
        new = self.scan(faults="on")
        row = wade_death.state_load(self.out)["deaths"]["fault_" + new[0]["id"]]
        self.assertEqual(row["fix"], "wanted")
        self.assertTrue(os.path.exists(os.path.join(self.out, "deaths", "fault_%s.md" % new[0]["id"])))
        self.assertTrue(os.path.exists(row["log"]), "fix() reads the record as the log")
        self.assertIsNone(wade_death.news(wade_death.state_load(self.out)), "a fault is no death in the client's news")

    def test_off_runs_no_detector(self):
        self.assertEqual(self.scan(faults="off"), [])
        self.assertFalse(os.path.exists(os.path.join(self.out, "faults")))

    def test_the_command_sets_the_mode(self):
        with mock.patch.object(wade_report.wade_db, "find_profile", return_value=self.profile):
            self.assertEqual(wade_report.main(["faults", "on", "--out", self.out]), 0)
            self.assertEqual(wade_death.state_load(self.out)["faults"], "on")
            self.assertEqual(wade_report.main(["faults", "report", "--out", self.out]), 0)
            self.assertEqual(wf.mode(wade_death.state_load(self.out)), "report")
            with self.assertRaises(SystemExit):
                wade_report.main(["faults", "maybe", "--out", self.out])
        self.assertEqual(wf.mode({}), "report", "the default")
        self.assertEqual(wf.mode({"faults": "sometimes"}), "report")


class Weekly(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.out = self.tmp.name
        self.now = T0 + 20 * 86400

    def tearDown(self):
        self.tmp.cleanup()

    def test_no_data_is_unknown_and_never_zero(self):
        db = database(self.out, started=T0)               # a wade 20 days old: nothing in either week
        text = slurp(wf.weekly(self.out, db, self.now, changelog=""))
        self.assertIn("| Deaths per wade | UNKNOWN | UNKNOWN |", text)
        self.assertIn("| Deepest ripple | UNKNOWN | UNKNOWN |", text)
        self.assertIn("p90 | UNKNOWN | UNKNOWN |", text)
        self.assertIn("hours from fault to release is UNKNOWN", text)
        self.assertNotIn("| Deaths per wade | 0", text)

    def test_the_measures_against_the_week_before(self):
        db = database(self.out, ripples=[(n, 100, 60, 1) for n in range(1, 5)], started=self.now - 3 * 86400)
        con = sqlite3.connect(db)
        con.execute("insert into wades(id, source, started, ended, version, deaths, last_ripple) values (2, 'log', ?, ?, 'x', 1, 30)", (self.now - 10 * 86400, self.now - 10 * 86400 + 99))
        con.execute("insert into ripples(wade, ripple, started, sec, combat, done) values (2, 1, ?, 300, 60, 1)", (self.now - 10 * 86400,))
        con.commit()
        con.close()
        text = slurp(wf.weekly(self.out, db, self.now, changelog=""))
        self.assertIn("| Deaths per wade | 0.00 | 1.00 |", text, "a real 0 is shown as 0")
        self.assertIn("| Deepest ripple | 4 | 30 |", text)
        self.assertIn("median (INFERRED: ripple seconds - combat seconds) | 40 | 240 |", text)

    # --- "Fights against players" (taom-lessons-review row 7)
    def pvp_csv(self, fights):
        """fights: [(days before now, our class, outcome)] -> the path of a scorecard-shaped CSV."""
        import csv
        path = os.path.join(self.out, "scorecard.csv")
        with open(path, "w", encoding="utf-8", newline="") as f:
            w = csv.writer(f)
            w.writerow(["log", "started", "opponent", "opp_class", "our_class", "outcome"])
            for i, (days, cls, outcome) in enumerate(fights):
                w.writerow(["f%d.log" % i, time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(self.now - days * 86400)), "Someone", "Magi", cls, outcome])
        return path

    def pvp_page(self, fights=None, path=None):
        db = database(self.out, started=T0)
        return slurp(wf.weekly(self.out, db, self.now, changelog="", pvp_csv=path or self.pvp_csv(fights)))

    def test_pvp_counts_per_class_for_two_weeks_with_unknown_and_small_sample(self):
        text = self.pvp_page([(1, "Serpent", "win"), (2, "Serpent", "loss"), (3, "Serpent", "no result (disconnected)"),
                              (9, "Serpent", "win"), (10, "Monk", "loss")])
        self.assertIn("## Fights against players", text)
        self.assertIn("| Serpent | 3 (small sample) | 1 | 1 | 1 | 1 (small sample) | 1 | 0 | 0 |", text)
        self.assertIn("| Monk | UNKNOWN | UNKNOWN | UNKNOWN | UNKNOWN | 1 (small sample) | 0 | 1 | 0 |", text, "no fight this week is UNKNOWN, never 0")
        self.assertNotIn("Someone", text, "no opponent name on the page")
        self.assertIn("no spar or test-dummy column", text)

    def test_pvp_five_fights_are_no_longer_a_small_sample(self):
        text = self.pvp_page([(d, "Serpent", "win") for d in (1, 2, 3, 4, 5)])
        self.assertIn("| Serpent | 5 | 5 | 0 | 0 | UNKNOWN |", text)

    def test_pvp_a_missing_or_empty_csv_is_unknown(self):
        text = self.pvp_page(path=os.path.join(self.out, "none.csv"))
        self.assertIn("UNKNOWN: the scorecard CSV is not there", text)

    def test_pvp_a_fight_older_than_two_weeks_is_in_no_cell(self):
        text = self.pvp_page([(60, "Serpent", "win")])
        self.assertIn("UNKNOWN: no fight in the CSV started in these two weeks.", text)

    def test_fault_to_release_matches_the_changelog_or_is_unknown(self):
        os.makedirs(os.path.join(self.out, "faults"))
        fid = "2026-12-20_101500_hand-move"
        for name in (fid, "2026-12-21_090000_armour-swap", "2026-12-21_091500_flag"):
            wade_death.write_file(os.path.join(self.out, "faults", name + ".md"), "x")
        change = "# Changelog\n\n## 2026-12-21 - v4.7.700: the lava walk\n\nFixes the fault %s.\n\n## 2026-12-18 - v4.7.690: other\n\nnothing\n" % fid
        self.assertEqual(wf.release_of(fid, change), "4.7.700")
        self.assertIsNone(wf.release_of("2026-12-21_090000_armour-swap", change))
        db = database(self.out, started=T0)
        tag_time = lambda tag: time.mktime((2026, 12, 20, 22, 15, 0, 0, 0, -1)) if tag == "4.7.700" else None
        now = time.mktime((2026, 12, 22, 12, 0, 0, 0, 0, -1))
        text = slurp(wf.weekly(self.out, db, now, changelog=change, tag_time=tag_time))
        self.assertIn("| %s | v4.7.700 | 12.0 |" % fid, text)
        self.assertIn("2 of 3 fault records have no release", text)
        self.assertIn("| Faults found (detectors + flags) | 3 | 0 |", text)
        self.assertIn("(flags) | 1 | 0 |", text)

    def test_the_week_is_due_once_in_7_days(self):
        self.assertTrue(wf.weekly_due({}, self.now))
        self.assertFalse(wf.weekly_due({"weekly_at": self.now - 6 * 86400}, self.now))
        self.assertTrue(wf.weekly_due({"weekly_at": self.now - 7 * 86400}, self.now))
        db = database(self.out, started=T0)
        wf.weekly_if_due(self.out, db, self.now)
        first = wade_death.state_load(self.out)["weekly_at"]
        wf.weekly_if_due(self.out, db, self.now + 3600)
        self.assertEqual(wade_death.state_load(self.out)["weekly_at"], first, "not written again in the same week")


class Exclusion(unittest.TestCase):
    """`wade_report.py faults exclude <id>` (assurance F3, 2026-12-14): a test flag leaves the weekly counts and the hand-off."""
    FLAG = "2026-12-21_091500_flag"
    REAL = "2026-12-20_101500_hand-move"

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.out = self.tmp.name
        os.makedirs(os.path.join(self.out, "faults"))
        for name in (self.FLAG, self.REAL):
            wade_death.write_file(os.path.join(self.out, "faults", name + ".md"), "summary: x\n")
        self.now = time.mktime((2026, 12, 22, 12, 0, 0, 0, 0, -1))
        self.db = database(self.out, started=T0)

    def tearDown(self):
        self.tmp.cleanup()

    def weekly(self):
        return slurp(wf.weekly(self.out, self.db, self.now, changelog=""))

    def test_an_excluded_flag_leaves_the_counts_and_the_handoff(self):
        text = self.weekly()
        self.assertIn("| Faults found (detectors + flags) | 2 | 0 |", text)
        self.assertIn("(flags) | 1 | 0 |", text)
        self.assertIn("not counted above | 0 | - |", text)
        self.assertEqual(wade_report.main(["faults", "exclude", self.FLAG, "a", "test", "of", "levi", "flag", "--out", self.out]), 0)
        state = wade_death.state_load(self.out)
        rows = state["faults_excluded"]
        self.assertEqual([(r["id"], r["reason"]) for r in rows], [(self.FLAG, "a test of levi flag")])
        self.assertIsInstance(rows[0]["at"], float)
        self.assertIn("faults: excluded %s from the counts and the hand-off: a test of levi flag" % self.FLAG, slurp(os.path.join(self.out, "auto.log")))
        text = self.weekly()
        self.assertIn("| Faults found (detectors + flags) | 1 | 0 |", text)
        self.assertIn("(flags) | 0 | 0 |", text)
        self.assertIn("not counted above | 1 | - |", text)
        self.assertIn("1 of 1 fault records have no release", text)
        self.assertEqual([k for k, _ in wf.outbox(self.out, state)], [self.REAL], "the hand-off skips it")
        status, says = cp.judge_handoff(state, {self.FLAG: self.now - 9000}, self.now)
        self.assertEqual(status, "OK", "the judge waits for no post of it")
        self.assertIn("1 excluded", says)
        failed = dict(state, posted={self.FLAG: {"ok": False, "tries": 3}})
        self.assertEqual(cp.judge_handoff(failed, {}, self.now)[0], "OK", "an excluded flag's refused posts are no FAIL")
        self.assertTrue(os.path.exists(os.path.join(self.out, "faults", self.FLAG + ".md")), "the record stays as evidence")

    def test_only_a_flag_with_a_reason_and_include_counts_it_again(self):
        with self.assertRaises(SystemExit):
            wade_report.main(["faults", "exclude", self.REAL, "not", "a", "flag", "--out", self.out])
        with self.assertRaises(SystemExit):
            wade_report.main(["faults", "exclude", self.FLAG, "--out", self.out])          # no reason
        with self.assertRaises(SystemExit):
            wade_report.main(["faults", "exclude", "2026-01-01_000000_flag", "a", "test", "--out", self.out])
        with self.assertRaises(SystemExit):
            wade_report.main(["faults", "exclude", "--out", self.out])
        with self.assertRaises(ValueError):
            wf.set_excluded(self.out, self.REAL, True, "a reason")
        self.assertEqual(wf.excluded(wade_death.state_load(self.out)), set(), "nothing was excluded by a refusal")
        self.assertEqual(wade_report.main(["faults", "exclude", self.FLAG, "a", "test", "--out", self.out]), 0)
        self.assertEqual(wade_report.main(["faults", "include", self.FLAG, "--out", self.out]), 0)
        self.assertEqual(wade_death.state_load(self.out)["faults_excluded"], [])
        self.assertIn("faults: %s is counted again" % self.FLAG, slurp(os.path.join(self.out, "auto.log")))
        self.assertIn("(flags) | 1 | 0 |", self.weekly())


class Judges(unittest.TestCase):
    NOW = T0

    def test_the_register_rows(self):
        self.assertEqual(cp.judge_faults({"faults_scan_at": self.NOW - 3600}, self.NOW)[0], "OK")
        self.assertEqual(cp.judge_faults({"faults_scan_at": self.NOW - 30 * 3600}, self.NOW)[0], "LATE")
        self.assertEqual(cp.judge_faults({}, self.NOW)[0], "UNVERIFIED")
        self.assertEqual(cp.judge_faults({"faults": "off"}, self.NOW)[0], "UNVERIFIED")
        self.assertEqual(cp.judge_flags(None, set(), self.NOW)[0], "UNVERIFIED")
        self.assertEqual(cp.judge_flags({"a": self.NOW - 7200}, set(), self.NOW)[0], "LATE")
        self.assertEqual(cp.judge_flags({"a": self.NOW - 7200}, {"a_flag"}, self.NOW)[0], "OK")
        self.assertEqual(cp.judge_handoff({"posted": {"x": {"ok": True, "tries": 1}}}, {"x": self.NOW - 9000}, self.NOW)[0], "OK")
        self.assertEqual(cp.judge_handoff({"posted": {}}, {"x": self.NOW - 9000}, self.NOW)[0], "LATE")
        self.assertEqual(cp.judge_weekly({"weekly_at": self.NOW - 86400}, self.NOW)[0], "OK")
        self.assertEqual(cp.judge_weekly({"weekly_at": self.NOW - 9 * 86400}, self.NOW)[0], "LATE")
        self.assertEqual(cp.judge_weekly({}, self.NOW)[0], "UNVERIFIED")


if __name__ == "__main__":
    unittest.main()
