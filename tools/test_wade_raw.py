"""The raw wade records (tools/wade_raw.py), and the seam to the recorder that writes them (misc_scripts/026, 011).

Run: python -B tools/test_wade_raw.py

`Seam` runs the REAL Lua recorder (lupa, as tools/run_lua_tests.py) and gives its file to the real Python readers. The game lines are real.
"""
import contextlib
import gzip
import io
import os
import sqlite3
import shutil
import sys
import tempfile
import time
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fightlog_import
import live_proof
import minmax_db
import mob_db
import supply_use
import wade_db
import wade_raw as wr

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
T0 = time.mktime((2026, 12, 14, 23, 59, 58, 0, 0, -1))
HEAD = "# LEVI wade record | version 4.7.682 | started 2026-12-14 23:59:58 | epoch %.3f | our class Serpent | part 1 | entered | rounds raw\n# rows: x\n" % (T0 + 0.25)
BODY = "23:59:58.250 V bal=1 eq=1 hp=11923\n23:59:59.900 | Health lost: 2278 (psychic).\n00:00:00.100 > queue addclear free ne\n00:00:00.154 | [System]: Added NE to your free queue.\n"
STOP = "# stopped: the wade ended | 4 rows | 2.0 s\n"


class Folder(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp(prefix="waderaw_")
        self.client, self.out, self.profile = (os.path.join(self.dir, x) for x in ("client", "out", "profile"))
        for d in (self.client, self.out, self.profile):
            os.makedirs(d)
        self.env = os.environ.get("LEVI_WADE_RAW")
        os.environ["LEVI_WADE_RAW"] = self.client

    def tearDown(self):
        if self.env is None:
            del os.environ["LEVI_WADE_RAW"]
        else:
            os.environ["LEVI_WADE_RAW"] = self.env
        shutil.rmtree(self.dir, ignore_errors=True)

    def shared(self, computer, name, text=HEAD + BODY + STOP):
        """A record as `shared_store.py get wades` writes it."""
        path = os.path.join(self.dir, "shared", computer, "Some Profile", name)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        return path

    def every(self, **kw):
        with mock.patch.dict(os.environ, {"LEVI_WADE_SHARED": os.path.join(self.dir, "shared")}):
            return wr.every_record(self.profile, [self.out], **kw)

    def write(self, name="2026-12-14_235958_Serpent.log", text=HEAD + BODY + STOP):
        path = os.path.join(self.client, name)
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        return path

    def stored(self):
        return sorted(os.listdir(wr.folder(self.out))) if os.path.isdir(wr.folder(self.out)) else []

    def said(self):
        path = os.path.join(self.out, "auto.log")
        if not os.path.exists(path):
            return ""
        with open(path, encoding="utf-8") as f:
            return f.read()


class Store(Folder):
    def test_a_closed_record_is_stored_read_back_and_then_deleted(self):
        src = self.write()
        self.assertEqual(wr.store(self.profile, self.out, time.time()), ["2026-12-14_235958_Serpent.log"])
        self.assertFalse(os.path.exists(src))
        with gzip.open(os.path.join(wr.folder(self.out), "2026-12-14_235958_Serpent.log.gz"), "rt", encoding="utf-8") as f:
            self.assertEqual(f.read(), HEAD + BODY + STOP)

    def test_an_open_record_stays_and_an_abandoned_one_goes(self):
        src = self.write(text=HEAD + BODY)
        self.assertEqual(wr.store(self.profile, self.out, time.time()), [])
        self.assertTrue(os.path.exists(src))
        self.assertEqual(len(wr.store(self.profile, self.out, time.time() + wr.ABANDONED + 60)), 1)

    def test_a_copy_that_does_not_read_back_keeps_the_client_file(self):
        src = self.write()
        real, wr.unpacked = wr.unpacked, lambda path: b"something else"
        try:
            self.assertEqual(wr.store(self.profile, self.out, time.time()), [])
        finally:
            wr.unpacked = real
        self.assertTrue(os.path.exists(src))
        self.assertEqual(self.stored(), [], "no half file stays either")
        self.assertIn("does not read back the same", self.said())

    def test_a_bad_write_leaves_the_stored_record_as_it_was(self):
        self.write()
        wr.store(self.profile, self.out, time.time())
        kept = os.path.join(wr.folder(self.out), self.stored()[0])
        longer = HEAD + BODY + STOP + "00:10:00.000 | more\n" + STOP
        for what in ("wrong bytes", "disk full"):
            src = self.write(text=longer)
            real = wr.gzip.compress

            def broken(data, *a, **k):
                if what == "disk full":
                    raise OSError(28, "No space left on device")
                return real(data[:-5], *a, **k)
            wr.gzip.compress = broken
            try:
                self.assertEqual(wr.after_import(self.profile, self.out, time.time()), [])
            finally:
                wr.gzip.compress = real
            self.assertEqual(wr.unpacked(kept), (HEAD + BODY + STOP).encode("utf-8"), what)
            self.assertTrue(os.path.exists(src), what)
            self.assertEqual(self.stored(), [os.path.basename(kept)], what)

    def test_a_full_disk_still_makes_room(self):
        self.write()
        os.makedirs(wr.folder(self.out))
        for day in range(1, 5):
            with open(os.path.join(wr.folder(self.out), "2026-12-0%d_100000_Serpent.log.gz" % day), "wb") as f:
                f.write(b"x" * 1000)
        old = os.path.join(wr.folder(self.out), "2026-12-01_100000_Serpent.log.gz.77.new")
        with open(old, "wb") as f:
            f.write(b"half")
        os.utime(old, (1, 1))
        real, limit, keep = wr.pack, wr.LIMIT, wr.KEEP
        wr.LIMIT, wr.KEEP = 2500, 1

        def full(data, dst):
            raise OSError(28, "No space left on device")
        wr.pack = full
        try:
            self.assertEqual(wr.after_import(self.profile, self.out, time.time()), [])
        finally:
            wr.pack, wr.LIMIT, wr.KEEP = real, limit, keep
        self.assertEqual(self.stored(), ["2026-12-03_100000_Serpent.log.gz", "2026-12-04_100000_Serpent.log.gz"])
        self.assertIn("not stored: [Errno 28]", self.said())

    def test_the_command_takes_no_record_into_another_folder(self):
        src, said = self.write(), io.StringIO()                         # self.out is not the default folder: a trial (2026-12-21)
        with contextlib.redirect_stdout(said):
            self.assertEqual(wr.main(["store", "--profile", self.profile, "--out", self.out]), 2)
            self.assertEqual(wr.main(["store", "--dry", "--profile", self.profile, "--out", self.out]), 0)
        self.assertIn("nothing stored", said.getvalue())
        self.assertTrue(os.path.exists(src))
        self.assertEqual(self.stored(), [])

    def test_the_command_waits_for_the_lock_of_the_scheduled_run(self):
        import wade_db
        import wade_report
        default, wade_db.OUT = wade_db.OUT, self.out
        self.addCleanup(setattr, wade_db, "OUT", default)
        src = self.write()
        with wade_report.Lock(self.out):
            with self.assertRaises(SystemExit) as stop:
                wr.main(["store", "--profile", self.profile, "--out", self.out])
        self.assertIn("another run", str(stop.exception))
        self.assertTrue(os.path.exists(src))
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(wr.main(["store", "--profile", self.profile, "--out", self.out]), 0)
        self.assertEqual(len(self.stored()), 1)
        self.assertFalse(os.path.exists(os.path.join(self.out, "lock")))

    def test_half_a_row_before_the_head_is_still_a_record(self):
        self.write(text="# LEVI wa\n" + HEAD + BODY + STOP)          # the client's first write was refused in the middle
        self.assertEqual(len(wr.store(self.profile, self.out, time.time())), 1)

    def test_a_file_that_the_client_still_holds_does_not_stop_the_others(self):
        first, second = self.write("2026-12-14_100000_Serpent.log"), self.write("2026-12-14_110000_Serpent.log")
        real = os.remove

        def held(path):
            if path == first:
                raise PermissionError(13, "in use")
            real(path)
        os.remove = held
        try:
            self.assertEqual(wr.store(self.profile, self.out, time.time()), ["2026-12-14_110000_Serpent.log"])
        finally:
            os.remove = real
        self.assertTrue(os.path.exists(first))
        self.assertEqual(wr.store(self.profile, self.out, time.time()), ["2026-12-14_100000_Serpent.log"], "the next run takes it")

    def test_another_record_with_the_name_is_not_written_over_and_a_longer_one_is(self):
        self.write()
        wr.store(self.profile, self.out, time.time())
        src = self.write(text=HEAD + "23:59:59.000 | another\n" + STOP)
        self.assertEqual(wr.store(self.profile, self.out, time.time()), [])
        self.assertTrue(os.path.exists(src))
        self.write(text=HEAD + BODY + STOP + "00:10:00.000 | more\n" + STOP)
        self.assertEqual(len(wr.store(self.profile, self.out, time.time())), 1)

    def test_a_file_that_is_not_a_wade_record_is_left(self):
        src = self.write(text="# LEVI fight log | version 4.7.682\n" + STOP)
        self.write("notes.log")
        self.assertEqual(wr.store(self.profile, self.out, time.time()), [])
        self.assertTrue(os.path.exists(src))

    def test_a_damaged_stored_record_does_not_read_and_does_not_raise(self):
        path = os.path.join(self.dir, "bad.gz")
        with open(path, "wb") as f:
            f.write(gzip.compress(b"x", mtime=0)[:10] + b"\xff" * 20)
        self.assertIsNone(wr.unpacked(path))

    def test_a_dry_run_changes_nothing(self):
        src = self.write()
        self.assertEqual(len(wr.store(self.profile, self.out, time.time(), dry=True)), 1)
        self.assertTrue(os.path.exists(src))
        self.assertEqual(self.stored(), [])

    def test_never_inside_a_git_work_tree(self):
        self.write()
        os.makedirs(os.path.join(self.out, ".git"))
        with self.assertRaises(RuntimeError):
            wr.store(self.profile, self.out, time.time())
        self.assertEqual(wr.after_import(self.profile, self.out, time.time()), [])
        self.assertIn("inside a git work tree", self.said())

    def test_the_limit_takes_the_oldest_and_spares_the_newest_and_the_named(self):
        os.makedirs(wr.folder(self.out))
        for day in range(1, 7):
            with open(os.path.join(wr.folder(self.out), "2026-12-0%d_100000_Serpent.log.gz" % day), "wb") as f:
                f.write(b"x" * 1000)
        with open(os.path.join(wr.folder(self.out), "keep.txt"), "w") as f:
            f.write("2026-12-01_100000_Serpent.log\n")
        self.assertEqual(wr.prune(self.out, limit=10000, keep=2), [])
        self.assertEqual(wr.prune(self.out, limit=3500, keep=2), ["2026-12-0%d_100000_Serpent.log.gz" % d for d in (2, 3, 4)])
        self.assertEqual(wr.prune(self.out, limit=0, keep=2), [], "the named one and the newest two stay, whatever the limit")
        self.assertEqual(self.said().count("deleted: the store is over its limit"), 3)

    def test_a_wade_goes_or_stays_with_all_its_parts_and_part_10_is_after_part_2(self):
        os.makedirs(wr.folder(self.out))
        names = ["2026-12-01_100000_Serpent.log"] + ["2026-12-01_100000_Serpent_part%d.log" % n for n in range(2, 13)]
        names += ["2026-12-02_100000_Magi.log", "2026-12-02_100000_Magi_part2.log", "2026-12-03_100000_Magi.log"]
        for n in names:
            with open(os.path.join(wr.folder(self.out), n + ".gz"), "wb") as f:
                f.write(b"x" * 1000)
        self.assertEqual(sorted((n for n in names if "Serpent" in n), key=wr.key)[-2:], ["2026-12-01_100000_Serpent_part11.log", "2026-12-01_100000_Serpent_part12.log"])
        newest = [os.path.basename(p) for p, _ in live_proof.records("", self.out)]
        self.assertEqual(newest[:2], ["2026-12-01_100000_Serpent_part4.log.gz", "2026-12-01_100000_Serpent_part5.log.gz"])
        with open(os.path.join(wr.folder(self.out), "keep.txt"), "w") as f:
            f.write("2026-12-01_100000_Serpent_part3.log\n")
        self.assertEqual(wr.prune(self.out, limit=14500, keep=1), ["2026-12-02_100000_Magi.log.gz", "2026-12-02_100000_Magi_part2.log.gz"],
                         "the named record stays whole; the next oldest goes whole, also when one part would have been enough")
        os.remove(os.path.join(wr.folder(self.out), "keep.txt"))
        self.assertEqual(len(wr.prune(self.out, limit=12500, keep=1)), 12)
        self.assertEqual(self.stored(), ["2026-12-03_100000_Magi.log.gz"])

    def test_the_importer_of_fight_logs_refuses_a_wade_record(self):
        src = self.write()
        argv, sys.argv = sys.argv, ["fightlog_import.py", src]
        try:
            with self.assertRaises(SystemExit) as stop:
                fightlog_import.main()
        finally:
            sys.argv = argv
        self.assertIn("never goes into kb/raw", str(stop.exception))


class Every(Folder):
    """One list of the records for every reader (2026-12-24: three of four never read the other computer's, and supply_use.py said "no raw wade
    records" on a computer whose client folder held eleven)."""
    OWN, STORED, OTHER = "2026-12-16_100000_Magi.log", "2026-12-15_100000_Serpent.log", "2026-12-14_100000_Runewarden.log"

    def three(self):
        self.write(self.STORED)
        wr.store(self.profile, self.out, time.time())
        self.write(self.OWN)
        for name in (self.OWN, self.STORED, self.OTHER):
            self.shared("DESKTOP", name)

    def test_the_client_the_store_and_the_other_computer_one_entry_a_name(self):
        self.three()
        got = self.every()
        self.assertEqual(list(got), [self.OTHER, self.STORED, self.OWN], "in the order of time")
        self.assertEqual(got[self.OWN], os.path.join(self.client, self.OWN), "our own file first")
        self.assertEqual(got[self.STORED], os.path.join(wr.folder(self.out), self.STORED + ".gz"), "then the store")
        self.assertIn("DESKTOP", got[self.OTHER])
        self.assertEqual(list(self.every(shared=False)), [self.STORED, self.OWN])

    def test_a_file_that_the_client_still_writes_is_not_closed(self):
        self.write(self.OWN, HEAD + BODY)
        self.assertEqual(list(self.every()), [self.OWN])
        self.assertEqual(list(self.every(closed_only=True)), [])
        self.assertEqual(list(self.every(closed_only=True, now=time.time() + wr.ABANDONED + 60)), [self.OWN])

    def test_each_reader_sees_all_three(self):
        self.three()
        names = [self.OTHER, self.STORED, self.OWN]
        plain = lambda paths: [os.path.basename(p).replace(".gz", "") for p in paths]
        env = {"LEVI_WADE_SHARED": os.path.join(self.dir, "shared")}
        with mock.patch.dict(os.environ, env), mock.patch.object(wade_db, "OUT", self.out), mock.patch.object(wade_db, "find_profile", return_value=self.profile):
            self.assertEqual(plain(p for p, k in live_proof.records(self.profile, self.out)), names)
            self.assertEqual(sorted(mob_db.raw_files(self.profile, [self.out])), names)
            self.assertEqual(plain(minmax_db.raw_files(self.profile)), names)
            self.assertEqual([n + ".log" for n, _ in supply_use.records(self.out)], names)
            said = io.StringIO()
            with contextlib.redirect_stdout(said):
                self.assertEqual(supply_use.main(["--out", self.out]), 0)
            self.assertIn("2026-12-14_100000_Runewarden 0.00 h", said.getvalue())
        with mock.patch.dict(os.environ, env), mock.patch.object(wade_db, "find_profile", side_effect=AssertionError("a trial folder reads no profile")):
            self.assertEqual([n + ".log" for n, _ in supply_use.records(self.out)], [self.STORED], "another --out: only the records in it")


class Supply(Folder):
    """tools/supply_use.py: the hours of a long wade, and the table that it prints for SUP.NEED."""
    def test_a_night_between_two_ripples_is_no_time_of_the_wade_and_the_wade_still_counts(self):
        os.makedirs(self.out, exist_ok=True)
        c = sqlite3.connect(os.path.join(self.out, "wades.db"))
        c.execute("create table wades(id int, class text, started real)")
        c.execute("create table ripples(wade int, ripple int, started real, sec real)")
        c.executemany("insert into wades values(?,?,?)", [(1, "Magi", 0), (2, "Bard", 500000)])
        # wade 1: 1 h, half an hour of pause, 1 h, a night of 10 h, 2 h; wade 2: 3 h
        c.executemany("insert into ripples values(?,?,?,?)", [(1, 1, 0, 3600), (1, 2, 5400, 3600), (1, 3, 45000, 7200), (2, 1, 500000, 10800)])
        c.commit()
        c.close()
        hours, wid, what, left = supply_use.long_wade(self.out, 10)
        self.assertEqual((round(hours, 3), wid, what), (4.5, 1, "Magi, ripples 1-3"))
        self.assertEqual(left, ["1 (Magi): 1 pause(s) between ripples, 10.0 h, not counted"])

    def test_the_rate_that_ships_stays_where_these_records_show_less(self):
        rates = supply_use.shipped()
        self.assertGreater(rates["mending"], 300)
        lua = os.path.join(self.dir, "s.lua")
        with open(lua, "w", encoding="utf-8") as f:
            f.write("SUP.LONG_HOURS = 2.5   -- x\nSUP.NEED = {\n  aurum = 5, mending = 100,\n  venom = 10,\n}\nSUP.DEEP = {\n  mana = 7,\n}\n")
        self.assertEqual(supply_use.shipped(lua), {"aurum": 2, "mending": 40, "venom": 4})

    def test_the_printed_table_keeps_a_higher_shipped_rate_and_is_stable(self):
        """One hour of a record with 30 sips of mending and 9 of mana; the wade is 2.004 h, the table says 2.00."""
        lua = os.path.join(self.dir, "s.lua")
        def ship(hours, **need):
            with open(lua, "w", encoding="utf-8") as f:
                f.write("SUP.LONG_HOURS = %.2f\nSUP.NEED = {\n  %s,\n}\n" % (hours, ", ".join("%s = %d" % kv for kv in sorted(need.items()))))
        def printed(hours):
            out = io.StringIO()
            use = {"mending": {"SIP": 30}, "mana": {"SIP": 9}}
            with mock.patch.object(supply_use, "records", lambda out: [("a", ["a"])]), mock.patch.object(supply_use, "counts_of", lambda paths: (use, 3600)), \
                    mock.patch.object(supply_use, "long_wade", lambda out, last: (hours, 1, "Serpent", [])), \
                    mock.patch.object(supply_use, "shipped", lambda real=supply_use.shipped: real(lua)), contextlib.redirect_stdout(out):
                code = supply_use.main(["--out", self.out, "--lua"])
            return code, out.getvalue()
        ship(2, mending=80, mana=10, ash=5)
        code, out = printed(2.004)
        self.assertEqual(code, 0)
        self.assertIn("SUP.LONG_HOURS = 2.00\n", out)
        self.assertIn("  ash = 5, mana = 18, mending = 80,\n", out)
        self.assertIn("stays: ash, mending\n", out)
        ship(2, ash=5, mana=18, mending=80)
        self.assertEqual(printed(2.004)[1], out, "its own output pasted in gives the same table")
        code, out = printed(None)
        self.assertEqual(code, 1)
        self.assertNotIn("SUP.NEED", out)


class Read(Folder):
    def test_the_rows_have_an_epoch_and_go_over_midnight(self):
        self.write()
        wr.store(self.profile, self.out, time.time())
        rows = list(wr.rows(os.path.join(wr.folder(self.out), self.stored()[0])))
        self.assertEqual([(round(t - T0, 3), n, kind) for t, n, kind, _ in rows], [(0.25, 1, "head"), (0.25, 3, "V"), (1.9, 4, "|"), (2.1, 5, ">"), (2.154, 6, "|")])

    def test_a_clock_that_is_set_back_an_hour_is_not_a_day(self):
        src = self.write(text=HEAD + "23:59:59.000 | a\n22:50:00.000 | b\n23:20:00.000 | c\n00:00:01.000 | d\n" + STOP)
        self.assertEqual([round(t - T0) for t, _, kind, _ in wr.rows(src) if kind == "|"], [1, -4198, -2398, 3])

    def test_the_hours_of_a_day_come_from_the_calendar(self):
        day = time.strptime("2026-11-01", "%Y-%m-%d")                    # 25 hours in America/Chicago
        for h in (0, 1, 3, 12, 23):
            self.assertEqual(time.localtime(wr.clock(day, 0, h, 30, 5.25))[:6], (2026, 11, 1, h, 30, 5))
        self.assertEqual(time.localtime(wr.clock(day, 1, 4, 0, 0))[:4], (2026, 11, 2, 4))

    def test_the_sips_text_counts_the_seconds_with_a_free_sip(self):
        src = os.path.join(self.client, "2026-12-14_235958_Serpent.log")
        start = "# LEVI wade record | version 4.7.820 | started 2026-12-14 12:00:00"
        rows = ["12:00:00.000 V hp=1000 maxhp=1000", "12:00:01.000 | Sip health at:             30%", "12:00:02.000 V hp=790", "12:00:02.500 P x", "12:00:03.000 P x",
                "12:00:03.000 | [Curing]: SIP HEALTH", "12:00:03.000 | The elixir heals and soothes you.", "12:00:05.000 V hp=500",
                "12:00:07.500 | You may drink another health or mana elixir.", "12:00:08.000 P x", "12:00:30.000 P x", "12:00:30.500 V hp=810",
                "12:00:30.600 | Your mind feels stronger and more alert.", "12:00:30.650 V hp=700", "12:00:30.850 P x", "12:00:30.900 V hp=810", "12:00:30.950 | You may drink another health or mana elixir.",
                "12:00:31.000 V hp=100", "12:00:31.250 | You have been slain by a rat."]
        with open(src, "w", encoding="utf-8") as f:
            f.write("\n".join([start] + rows) + "\n")
        text = wr.sips_text(src).splitlines()
        self.assertTrue(text[0].endswith("12:00:01 30%"), text[0])
        self.assertIn("1 in 0 min, 1 of them by the server", text[1])
        self.assertTrue(text[2].endswith(" 3 s"), text[2])                       # 1.0 before the sip, 0.5 and 1.0 (a pause) and 0.5 after it, 0.25
        self.assertTrue(text[3].endswith("12:00:31 1.8 s"), text[3])

    def test_the_lag_text_keeps_the_delayed_and_the_burst_apart(self):
        src = self.write(text=HEAD + "23:59:58.300 L own 54 busy 2 burst 0 mud 51 | queue add free ne\n23:59:58.400 L own 131 busy 0 burst 2 mud 60 | x\n"
                         "23:59:58.500 L not busy 900 busy 850 | x\n23:59:58.600 L any 12 n 1\n23:59:58.700 S 850 pass\n" + STOP)
        text = wr.lag_text(src)
        self.assertIn("own answer, alone:      n 1, median 54 ms", text)
        self.assertIn("in a burst: n 1, median 131 ms", text)
        self.assertIn("answers thrown away:               busy 1", text)
        self.assertIn("stalls of our client:              n 1, median 850 ms", text)


class Seam(Folder):
    LUA = """
local clock = %(t0)f
local handlers, line_trigger = {}, nil
getEpoch = function() return clock end
registerAnonymousEventHandler = function(e, f) handlers[e] = handlers[e] or {}; table.insert(handlers[e], f); return 1 end
killAnonymousEventHandler = function() end
local timers = {}
tempTimer = function(d, f) timers[#timers + 1] = { at = clock + d, f = f }; return #timers end
killTimer = function(id) if timers[id] then timers[id].f = nil end end
killTrigger = function() end
local function go(sec)                                   -- the event loop: every timer at its time
  local to = clock + sec
  while true do
    local best
    for i, t in ipairs(timers) do if t.f and t.at <= to + 1e-9 and (not best or t.at < timers[best].at) then best = i end end
    if not best then break end
    local f = timers[best].f
    timers[best].f, clock = nil, math.max(clock, timers[best].at)
    f()
  end
  clock = math.max(clock, to)
end
tempRegexTrigger = function(_, f) line_trigger = f; return 1 end
ataxiaEcho = function() end
ataxia_isMaintainer = function() return true end
ataxiaVersion = "4.7.682"
ataxiaTemp, ataxiaBasher, ataxia = {}, { inMnemosyne = false }, { settings = {}, afflictions = {}, defences = {} }
gmcp = { Char = { Status = { class = "Serpent" }, Vitals = { hp = "11923", bal = "1" }, Items = {}, Afflictions = {}, Defences = {} }, Room = {}, IRE = {}, Comm = { Channel = {} } }
getMudletHomeDir = function() return "x" end
local open = io.open
io.open = function(path, mode) return open(DIR .. "/" .. path:match("[^/]+$"), mode) end
dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/011_Lag.lua")
dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/026_Fight_Log.lua")
local function fire(e, ...) for _, f in ipairs(handlers[e] or {}) do f(e, ...) end end
local function feed(text) line = text; isPrompt = function() return false end; line_trigger() end
ataxiaBasher.inMnemosyne = true
fire("mnemosyne entered", "wade started")
feed("Health lost: 2278 (psychic).")
for _ = 1, 2 do                                          -- the first answer only starts the beat
  go(1)
  fire("sysDataSendRequest", "queue addclear free ne")
  go(0.054)
  feed("[System]: Added NE to your free queue.")
end
feed('Agathon tells you, "a secret"')
ataxiaVersion = "4.7.683"
dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/026_Fight_Log.lua")
feed("You splash into boiling lava!")
fire("sysExitEvent")
io.open = open
"""

    def test_what_the_recorder_writes_the_tools_store_read_and_prove(self):
        import run_lua_tests
        if run_lua_tests.lupa is None:
            self.skipTest("no lupa")
        here = os.getcwd()
        os.chdir(ROOT)
        try:
            lua = run_lua_tests.make_runtime()
            lua.globals().DIR = self.client.replace("\\", "/")
            lua.execute(self.LUA % {"t0": T0 + 0.25})
        finally:
            os.chdir(here)
        self.assertEqual(wr.store(self.profile, self.out, time.time()), ["2026-12-14_235958_Serpent.log"])
        path = os.path.join(wr.folder(self.out), "2026-12-14_235958_Serpent.log.gz")
        rows = list(wr.rows(path))
        self.assertEqual(rows[0][2], "head")
        at = {text: t for t, _, _, text in rows}
        self.assertAlmostEqual(at["queue addclear free ne"] - T0, 2.304, places=3)
        self.assertIn("own 54 busy 0 burst 0 | queue addclear free ne", at)
        self.assertEqual(wr.lag_text(path).splitlines()[0].split(":", 1)[1].strip(), "n 1, median 54 ms, p95 54 ms, worst 54 ms")
        self.assertIn("first 1", wr.lag_text(path))
        self.assertNotIn("secret", wr.unpacked(path).decode("utf-8"))
        src = live_proof.read_record(path)
        self.assertEqual((src.version, [v for _, v in src.notes]), ("4.7.682", ["4.7.683"]), "a row of release 4.7.683 counts from the reload on")
        self.assertIn((at["You splash into boiling lava!"], "|"), [(t, kind) for t, _, _, kind in src.lines])


if __name__ == "__main__":
    unittest.main()
