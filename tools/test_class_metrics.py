"""The class metrics (tools/class_metrics.py): the table it keeps in wades.db and the class it picks for a time budget.

Run: python -B tools/test_class_metrics.py

The database is built from the real schema (tools/wade_db.py SCHEMA) with made-up rows, so each expected value is a literal.
"""
import os
import shutil
import sqlite3
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wade_db
import class_metrics as cm


class ClassMetrics(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp(prefix="class_metrics_")
        self.db = os.path.join(self.dir, "wades.db")
        con = sqlite3.connect(self.db)
        con.executescript(wade_db.SCHEMA)
        wid = 0
        # Fast: 12 wades to ripple 20, 2 min a ripple. Deep: 12 wades to ripple 40, 6 min a ripple. Few: 3 wades to ripple 90.
        for cl, depth, sec in (("Fast", 20, 120), ("Deep", 40, 360), ("Few", 90, 60)):
            for _ in range(12 if cl != "Few" else 3):
                wid += 1
                con.execute("INSERT INTO wades(id, class, last_ripple) VALUES (?,?,?)", (wid, cl, depth))
                con.execute("INSERT INTO ripples(wade, ripple, sec, deaths) VALUES (?,?,?,?)", (wid, 1, sec, 1 if cl == "Deep" else 0))
        # Bashing: Grinder 2 h at 300000 XP and 20000 gold an hour; Rich 2 h at 100000 XP and 90000 gold; Brief 0.5 h at 999999.
        con.execute("INSERT INTO visits(class, sec, xp, gold, kills) VALUES ('Grinder', 7200, 600000, 40000, 100)")
        con.execute("INSERT INTO visits(class, sec, xp, gold, kills) VALUES ('Rich', 7200, 200000, 180000, 100)")
        con.execute("INSERT INTO visits(class, sec, xp, gold, kills) VALUES ('Brief', 1800, 500000, 500000, 10)")
        con.commit()
        con.close()

    def tearDown(self):
        shutil.rmtree(self.dir, ignore_errors=True)

    def stored(self):
        con = sqlite3.connect(self.db)
        try:
            return {(c, m): (v, n) for c, m, v, n in con.execute("SELECT class, measure, value, n FROM class_metrics")}
        finally:
            con.close()

    def test_the_table_is_kept_in_the_database(self):
        cm.refresh(self.db)
        t = self.stored()
        self.assertEqual(t[("Deep", "wade_ripple_avg")], (40.0, 12))
        self.assertEqual(t[("Fast", "ripple_minutes")], (2.0, 12))
        self.assertEqual(t[("Deep", "deaths_per_10_ripples")], (10.0, 12))
        self.assertEqual(t[("Grinder", "bash_xp_per_hour")], (300000.0, 20))
        self.assertEqual(t[("Rich", "bash_gold_per_hour")], (90000.0, 20))

    def test_a_second_run_replaces_the_rows(self):
        cm.refresh(self.db)
        cm.refresh(self.db)
        con = sqlite3.connect(self.db)
        n = con.execute("SELECT count(*) FROM class_metrics WHERE class = 'Deep' AND measure = 'wade_ripple_avg'").fetchone()[0]
        con.close()
        self.assertEqual(n, 1)

    def test_short_time_picks_the_fast_class_long_time_the_deep_one(self):
        rows = cm.refresh(self.db)
        self.assertEqual(cm.pick(rows, 30, "depth")[0], "Fast")      # Fast 15 ripples, Deep 5
        self.assertEqual(cm.pick(rows, 240, "depth")[0], "Deep")     # Fast capped at 20, Deep 40

    def test_a_small_sample_is_never_picked(self):
        rows = cm.refresh(self.db)
        self.assertNotEqual(cm.pick(rows, 60, "depth")[0], "Few")
        self.assertNotEqual(cm.pick(rows, 60, "xp")[0], "Brief")

    def test_depth_needs_ten_timed_ripples(self):
        con = sqlite3.connect(self.db)
        for wid in range(100, 112):                      # Lucky: 12 wades to ripple 60, but only 1 timed ripple of 30 s
            con.execute("INSERT INTO wades(id, class, last_ripple) VALUES (?,?,?)", (wid, "Lucky", 60))
        con.execute("INSERT INTO ripples(wade, ripple, sec, deaths) VALUES (100, 1, 30, 0)")
        con.commit()
        con.close()
        rows = cm.refresh(self.db)
        self.assertEqual(cm.pick(rows, 240, "depth")[0], "Deep")

    def test_xp_and_gold_pick_by_rate(self):
        rows = cm.refresh(self.db)
        self.assertEqual(cm.pick(rows, 60, "xp")[0], "Grinder")
        self.assertEqual(cm.pick(rows, 60, "gold")[0], "Rich")
        self.assertEqual(round(cm.pick(rows, 30, "gold")[1]), 45000)

    def test_no_database_is_not_run(self):
        self.assertEqual(cm.main(["--db", os.path.join(self.dir, "none.db")]), 2)


if __name__ == "__main__":
    unittest.main()
